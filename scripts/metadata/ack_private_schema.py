import json
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

root = Path(__file__).resolve().parents[2]
output = Path(sys.argv[1])
name = 'HR_Employee_Policy_Ack__c'
source = root / 'force-app/main/default/objects' / name
namespace = 'http://soap.sforce.com/2006/04/metadata'
ET.register_namespace('', namespace)
tag = lambda local: f'{{{namespace}}}{local}'
body = ET.parse(source / f'{name}.object-meta.xml').getroot()
field = ET.parse(source / 'fields/HR_Employee__c.field-meta.xml').getroot()
if (body.findtext(tag('sharingModel')), body.findtext(tag('externalSharingModel'))) != ('Private', 'Private'):
    raise ValueError('Modelo privado obligatorio')
if [field.findtext(tag(key)) for key in ('fullName', 'type', 'referenceTo', 'required', 'deleteConstraint')] != ['HR_Employee__c', 'Lookup', 'HR_Employee__c', 'true', 'Restrict']:
    raise ValueError('Lookup requerido a empleado obligatorio')
if output.exists() and any(output.iterdir()):
    raise ValueError('El destino temporal debe estar vacio')
(output / 'objects').mkdir(parents=True)
if sys.argv[2] == 'lookup':
    field.tag = tag('fields')
    body.insert(list(body).index(body.find(tag('label'))), field)
elif sys.argv[2] != 'sharing':
    raise ValueError('Etapa no admitida')
ET.ElementTree(body).write(output / 'objects' / f'{name}.object', encoding='utf-8', xml_declaration=True)
manifest = ET.Element(tag('Package'))
types = ET.SubElement(manifest, tag('types'))
ET.SubElement(types, tag('members')).text = name
ET.SubElement(types, tag('name')).text = 'CustomObject'
ET.SubElement(manifest, tag('version')).text = json.loads((root / 'sfdx-project.json').read_text(encoding='utf-8'))['sourceApiVersion']
ET.ElementTree(manifest).write(output / 'package.xml', encoding='utf-8', xml_declaration=True)