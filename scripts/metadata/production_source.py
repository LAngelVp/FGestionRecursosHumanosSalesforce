"""Prepare clean 2GP sources offline; never create a package version or contact an org."""
import argparse
import json
import shutil
import tempfile
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
NS = '{http://soap.sforce.com/2006/04/metadata}'
SHARED_PLANS = {'HR_Query_Config.SeedApplications.md-meta.xml', 'HR_Query_Config.DemoRouteCheck.md-meta.xml'}


def fixture(file):
    if file.parent.name == 'staticresources':
        return file.name.startswith('HR_Demo')
    if file.parent.name != 'customMetadata' or file.name in SHARED_PLANS:
        return False
    return file.name.startswith(tuple(f'HR_{kind}.{prefix}' for kind in ('Query_Config', 'System_Config') for prefix in ('Demo', 'Seed')))


def stage(destination):
    destination = destination.resolve()
    if destination.exists() or destination.is_relative_to(ROOT):
        raise ValueError('Use una ruta nueva fuera del checkout.')
    destination.mkdir(parents=True, mode=0o700)
    try:
        package = ROOT / 'force-app'
        excluded, included = [], []
        for file in sorted(package.rglob('*')):
            if file.is_symlink():
                raise ValueError('No se admiten enlaces en la raíz productiva.')
            if not file.is_file():
                continue
            relative = file.relative_to(ROOT)
            if fixture(file):
                excluded.append(relative.as_posix())
                continue
            target = destination / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(file, target)
            included.append(relative.as_posix())
        for file in ('sfdx-project.json', 'config/project-scratch-def.json'):
            target = destination / file
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / file, target)
        config = json.loads((destination / 'sfdx-project.json').read_text(encoding='utf-8'))
        if [(entry['path'], entry.get('postInstallScript')) for entry in config['packageDirectories']] != [('force-app', 'HR_InstallHandler')]:
            raise ValueError('Descriptor y raíz de distribución incompatibles.')
        base = destination / 'force-app/main/default'
        plans = {path.name for path in (base / 'customMetadata').glob('*.md-meta.xml')}
        if not SHARED_PLANS.issubset(plans) or 'HR_System_Config.DemoPins.md-meta.xml' in plans or not excluded:
            raise ValueError('Separación de fixtures no verificable.')
        if any(fixture(path) for path in base.rglob('*') if path.is_file()) or (destination / 'scripts').exists():
            raise ValueError('Se incluyeron fixtures o scripts de prácticas.')
        for relative in ('classes/oleada2_operacion/HR_InstallHandler.cls', 'classes/core/HR_NamespaceUtil.cls', 'staticresources/SheetJS.resource'):
            if not (base / relative).is_file():
                raise ValueError('Componente productivo ausente: '+relative)
        for file in (base / 'customMetadata').glob('HR_Runtime_Handler.*.md-meta.xml'):
            pairs = {node.findtext(NS+'field'): node.findtext(NS+'value') for node in ET.parse(file).findall(NS+'values')}
            if pairs.get('Is_Active__c') == 'true' and not list((base/'classes').glob('*/'+pairs['Apex_Class_Name__c']+'.cls')):
                raise ValueError('Falta el handler de '+file.name)
        return {'archivosFuente': len(included), 'fixturesExcluidos': len(excluded)}
    except BaseException:
        shutil.rmtree(destination)
        raise


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if args.output:
        print(json.dumps(stage(args.output)))
    else:
        with tempfile.TemporaryDirectory(prefix='hr-product-') as scratch:
            print(json.dumps(stage(Path(scratch) / 'distribution')))