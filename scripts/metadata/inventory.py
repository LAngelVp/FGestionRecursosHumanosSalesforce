"""Count committed-format Salesforce definitions; never contact an org."""
import json
import re
from pathlib import Path
from xml.etree import ElementTree as ET

BASE = Path(__file__).resolve().parents[2] / 'force-app/main/default'
NS = '{http://soap.sforce.com/2006/04/metadata}'


def inventory():
    objects, types, settings = [], [], []
    for path in BASE.glob('objects/*/*.object-meta.xml'):
        bucket = types if path.parent.name.endswith('__mdt') else settings if ET.parse(path).find(NS+'customSettingsType') is not None else objects
        bucket.append(path.parent.name)
    patterns = {'Campos XML':'objects/*/fields/*.field-meta.xml','Registros CMDT':'customMetadata/*.md-meta.xml','Clases Apex':'classes/*/*.cls','Triggers':'triggers/*.trigger','Bundles LWC':'lwc/*/*.js-meta.xml','Flows':'flows/*.flow-meta.xml','Permission sets':'permissionsets/*.permissionset-meta.xml','Páginas Visualforce PDF':'pages/*.page','Pestañas custom':'tabs/*.tab-meta.xml','FlexiPages':'flexipages/*.flexipage-meta.xml','Page layouts':'layouts/*.layout-meta.xml','Tipos de informe':'reportTypes/*.reportType-meta.xml'}
    counts = {key:len(list(BASE.glob(pattern))) for key,pattern in patterns.items()}
    labels = [node.findtext(NS+'fullName') for node in ET.parse(BASE/'labels/CustomLabels.labels-meta.xml').findall(NS+'labels')]
    assert len(labels)==len(set(labels)), 'Duplicate Custom Label'
    methods = 0
    for path in BASE.glob('classes/tests/*.cls'):
        source = re.sub(r"/\*[\s\S]*?\*/|//[^\n]*|'(?:\\.|[^'\\])*'",' ',path.read_text(encoding='utf-8'))
        methods += len(re.findall(r'(?:@isTest(?:\s*\([^)]*\))?\s+(?:(?:private|public|static)\s+)*|\btestMethod\s+)void\s+\w+\s*\(',source,re.I))
    counts.update({'Objetos de negocio':len(objects),'Tipos CMDT':len(types),'Custom settings':len(settings),'Custom Labels':len(labels),'Métodos de prueba Apex':methods})
    return {'counts':counts,'objects':sorted(objects),'bundles':sorted(path.parent.name for path in BASE.glob('lwc/*/*.js-meta.xml'))}


if __name__=='__main__': print(json.dumps(inventory(),ensure_ascii=True))