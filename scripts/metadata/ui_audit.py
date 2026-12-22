"""Audit native Lightning templates. --format-spacing applies only SLDS layout classes."""
import argparse
import re
from collections import Counter
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUNDLES = ROOT / 'force-app/main/default/lwc'
DESIGN = 'hrDesignSystem'
VOID = {'input', 'img', 'br', 'hr', 'meta', 'link', 'wbr'}
ACTIONS = {'lightning-button', 'lightning-button-icon', 'lightning-button-group'}
INPUTS = {'lightning-input', 'lightning-input-field', 'lightning-textarea', 'lightning-record-picker', 'lightning-combobox', 'lightning-radio-group', 'lightning-input-location'}
DIRECT = {('hrContractApprovals','salary'):'salary',('hrContractApprovals','email'):'email',('hrContractApprovals','note'):'note',('hrDeviceAdmin','name'):'device',('hrAttendanceMatrix','first'):'date',('hrAttendanceMatrix','lightning-textarea'):'reason',('hrAttendanceKiosk','password'):'token',('hrTeamAttendance','date'):'date'}


class Template(HTMLParser):
    def __init__(self, path):
        super().__init__(convert_charrefs=False)
        self.path = path
        self.source = path.read_text(encoding='utf-8')
        self.stack, self.issues, self.edits, self.bindings = [], [], [], []
        self.counts = Counter()
        self.offsets = [0] + [hit.end() for hit in re.finditer('\n', self.source)]
        self.feed(self.source)
        self.close()
        if self.stack:
            self.issues.append('unclosed tags: '+str([tag for tag, _ in self.stack]))

    def handle_starttag(self, tag, attributes):
        attrs = dict(attributes)
        css = (attrs.get('class') or '').split()
        parents = [name for name, _ in self.stack]
        ancestry = [cl for _, data in self.stack for cl in (data.get('class') or '').split()]
        footer = 'lightning-modal-footer' in parents or 'slds-modal__footer' in ancestry
        modal = 'lightning-modal-body' in parents or 'slds-modal__content' in ancestry or any(data.get('role') == 'dialog' for _, data in self.stack)
        if tag in ACTIONS | {'button'} and modal and not footer:
            self.issues.append('action inside modal content')
        if tag == 'lightning-record-form' and attrs.get('mode') != 'readonly':
            self.issues.append('implicit editable layout actions')
        if tag in ('table','lightning-datatable','lightning-tree-grid'):
            self.counts['tables'] += 1
            if 'hr-table-frame' not in ancestry: self.issues.append('table without a design-system frame')
        if tag in INPUTS:
            self.counts['controls'] += 1
        if tag in ('lightning-input','lightning-textarea') and not attrs.get('lwc:spread') and attrs.get('type') not in ('checkbox','file') and 'read-only' not in attrs:
            key = attrs.get('name') or attrs.get('type') or tag
            rule = 'search' if key=='search' else DIRECT.get((self.path.parent.name,key))
            if not rule: self.issues.append('editable scalar without a declared rule: '+key)
            else:
                line,column=self.getpos(); self.bindings.append((self.offsets[line-1]+column+len(tag)+1,f' data-rule="{rule}" lwc:spread={{controls.{rule}}}'))
        if tag in ACTIONS:
            self.counts['actions'] += 1
        add = []
        if tag in ACTIONS and 'lightning-button-group' not in parents and not footer:
            if not any('m-around_' in cl or 'm-vertical_' in cl for cl in css):
                add.append('slds-var-m-vertical_small')
            if not any('m-around_' in cl or 'm-horizontal_' in cl for cl in css):
                add.append('slds-var-m-horizontal_x-small')
        if 'slds-grid' in css and 'slds-wrap' in css and not any('gutters' in cl for cl in css) and not footer:
            add.append('slds-gutters_small')
        if any('size_1-of-2' in cl for cl in css) and not any('gutters' in cl or 'p-around_' in cl for cl in css+ancestry):
            add.append('slds-var-p-around_x-small')
        if add:
            line, column = self.getpos(); start = self.offsets[line-1]+column
            raw = self.get_starttag_text(); match = re.search(r'\sclass="([^"]*)"',raw)
            if attrs.get('class','').startswith('{'):
                self.issues.append(f'{line}: review dynamic spacing')
            else:
                point = start+(match.end(1) if match else 1+len(tag)); self.edits.append((point,' '+' '.join(add) if match else ' class="'+' '.join(add)+'"'))
        if tag not in VOID: self.stack.append((tag,attrs))

    def handle_endtag(self, tag):
        if not self.stack or self.stack[-1][0]!=tag: self.issues.append('unexpected closing '+tag)
        else: self.stack.pop()

    def apply(self, edits):
        result = self.source
        for at, text in sorted(edits,reverse=True): result = result[:at]+text+result[at:]
        if result != self.source: self.path.write_text(result,encoding='utf-8',newline='\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__); parser.add_argument('--format-spacing',action='store_true'); parser.add_argument('--bind-controls',action='store_true'); args = parser.parse_args()
    files = sorted(BUNDLES.glob('*/*.html')); problems = []; totals = Counter()
    for path in files:
        audit = Template(path)
        edits=(audit.edits if args.format_spacing else [])+(audit.bindings if args.bind_controls else [])
        if edits: audit.apply(edits); audit = Template(path)
        totals.update(audit.counts)
        problems += [f'{path.parent.name}: {issue}' for issue in audit.issues]
        if audit.edits: problems.append(f'{path.parent.name}: {len(audit.edits)} spacing changes required')
        if audit.bindings: problems.append(f'{path.parent.name}: {len(audit.bindings)} missing validation bindings')
    bundles = sorted(path.parent for path in BUNDLES.glob('*/*.js-meta.xml'))
    shared = BUNDLES / DESIGN
    if shared not in bundles or not (shared / (DESIGN+'.css')).is_file() or list(shared.glob('*.js')) or list(shared.glob('*.html')):
        problems.append('missing native CSS-only design bundle')
    consumers = [bundle for bundle in bundles if bundle!=shared]
    for bundle in consumers:
        sheet = bundle / (bundle.name+'.css')
        if not sheet.is_file(): problems.append(f'{bundle.name}: missing stylesheet'); continue
        imports = re.findall(r'@import\s+([^;]+);',sheet.read_text(encoding='utf-8'))
        if imports != ["'c/"+DESIGN+"'"]: problems.append(f'{bundle.name}: expected one native design-system import')
    if problems: raise SystemExit('\n'.join(problems))
    print(f'{len(consumers)} consumers + 1 CSS bundle; {len(files)} templates; {totals["tables"]} framed tables; {totals["actions"]} action hosts; {totals["controls"]} controls. Modal structure and spacing OK.')


if __name__ == '__main__': main()