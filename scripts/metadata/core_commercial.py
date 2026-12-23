"""Materialize the commercial Core HR DX catalog locally; --check never writes."""
import json
import sys
from pathlib import Path
from xml.dom import minidom
from xml.sax.saxutils import escape

BASE = Path(__file__).resolve().parents[2] / 'force-app/main/default'
CHECK = '--check' in sys.argv
HEADER = '<?xml version="1.0" encoding="UTF-8"?>\n'
NS = 'http://soap.sforce.com/2006/04/metadata'


def store(path, body):
    dest = BASE / path
    if dest.exists() and dest.read_text(encoding='utf-8') == body:
        return
    if CHECK:
        raise ValueError(f'Metadata distinta: {path}')
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(body, encoding='utf-8', newline='\n')


def tag(name, value):
    text = str(value).lower() if isinstance(value, bool) else str(value)
    return f'<{name}>{escape(text)}</{name}>'


def xml(path, root, body, attrs=''):
    store(path, HEADER + f'<{root} xmlns="{NS}"{attrs}>\n{body}\n</{root}>\n')


def api(name):
    return f'HR_{name}__c'


def catalog(kind, key, values):
    parts = [tag('label', key), tag('protected', False)]
    for field, value in values.items():
        typ = 'boolean' if isinstance(value, bool) else 'double' if isinstance(value, int) else 'string'
        text = str(value).lower() if isinstance(value, bool) else str(value)
        parts.append('    <values>' + tag('field', field) + f'<value xsi:type="xsd:{typ}">{escape(text)}</value></values>')
    xml(f'customMetadata/HR_{kind}.{key}.md-meta.xml', 'CustomMetadata', '\n'.join(parts), ' xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema"')


def config(key, value):
    if isinstance(value, dict):
        value = json.dumps(value, separators=(',', ':'))
    assert len(value) <= 255
    catalog('System_Config', key, {'Config_Key__c':key, 'Config_Value__c':value, 'Module__c':'Core', 'Is_Active__c':True})


def plan(key, object_name, columns, where='', limit=501, order=None):
    fields = ','.join(col if col in ('Id', 'Name', 'CreatedDate', 'OwnerId') else api(col) for col in columns.split())
    assert len(fields) < 255 and len(where) < 255 and limit > 0, key
    values = {'Object_API_Name__c':api(object_name), 'Fields_CSV__c':fields, 'Query_Limit__c':limit, 'Is_Active__c':True}
    if where:
        values['Where_Clause__c'] = where
    if order:
        values['Order_By__c'] = order
    catalog('Query_Config', 'Core'+key, values)


def field(object_name, name, label, typ, arg=None, required=False):
    values = {'fullName':api(name), 'label':label, 'type':typ}
    suffix = ''
    if required:
        values['required'] = True
    if typ in ('Text', 'Key', 'LongTextArea'):
        values['length'] = arg
        if typ == 'Key':
            values.update(type='Text', externalId=True, unique=True)
        if typ == 'LongTextArea':
            values['visibleLines'] = 3
    if typ == 'Checkbox':
        values['defaultValue'] = arg
    if typ in ('Lookup','MasterDetail'):
        target, relation = arg
        values.update(referenceTo=target if target=='User' else api(target), relationshipName='HR_'+relation, relationshipLabel=label)
        if typ == 'MasterDetail':
            values['writeRequiresMasterRead'] = True
        else:
            values['deleteConstraint'] = 'SetNull' if target=='User' else 'Restrict'
    if typ in ('Currency','Number'):
        values['precision'], values['scale'] = arg
    if typ == 'Picklist':
        items = ''.join('<value>'+tag('fullName',item)+tag('default',index==0)+tag('label',item.replace('_',' '))+'</value>' for index,item in enumerate(arg.split()))
        suffix = '<valueSet><restricted>true</restricted><valueSetDefinition><sorted>false</sorted>'+items+'</valueSetDefinition></valueSet>'
    order = 'fullName defaultValue deleteConstraint externalId label length precision referenceTo relationshipLabel relationshipName required scale type unique visibleLines writeRequiresMasterRead'.split()
    xml(f'objects/{api(object_name)}/fields/{api(name)}.field-meta.xml','CustomField','\n'.join(tag(key,values[key]) for key in order if key in values)+suffix)


MODEL = {
    'Disciplinary_Action': ('Acta disciplinaria','Actas disciplinarias','ACT',[
        ('Employee','Empleado','MasterDetail',('Employee','DisciplinaryActions')),('Action_Type','Tipo de acción','Picklist','Llamada_Atencion Amonestacion_Escrita Acta_Administrativa Suspension'),('Incident_Date','Fecha del incidente','Date',None,True),('Reported_By','Reportado por','Lookup',('User','DisciplineReports')),('Description','Descripción','LongTextArea',4000),('Policy_Clause','Cláusula aplicable','Text',255),('Witnesses','Testigos','Text',255),('Resolution','Resolución','LongTextArea',2000),('Status','Estado','Picklist','Abierta Firmada Cerrada')]),
    'Service_Request': ('Solicitud RH','Solicitudes RH','SR',[
        ('Employee','Empleado','MasterDetail',('Employee','ServiceRequests')),('Requested_By','Solicitante','Lookup',('User','ServiceRequests')),('Request_Type','Tipo de solicitud','Picklist','Constancia_Laboral Cambio_Domicilio Cambio_Telefono_Correo Cambio_Contacto_Emergencia Consulta_RH'),('Details','Detalle','LongTextArea',2000),('Proposed_Value','Valor propuesto','LongTextArea',500),('Status','Estado','Picklist','Abierta En_Revision Aprobada Rechazada'),('Resolution_Notes','Notas de resolución','LongTextArea',1000),('Resolved_By','Resuelta por','Lookup',('User','ResolvedRequests')),('Resolved_Date','Fecha de resolución','DateTime')]),
    'Company_Policy': ('Política de empresa','Políticas de empresa',None,[
        ('Version','Versión','Text',20),('Category','Categoría','Picklist','Reglamento_Interior Seguridad_Higiene Privacidad Teletrabajo_NOM037 Codigo_Etica'),('Publish_Date','Fecha de publicación','Date'),('Is_Mandatory','Obligatoria','Checkbox',False),('Is_Active','Vigente','Checkbox',True),('Summary','Resumen','LongTextArea',2000)]),
    'Policy_Ack': ('Acuse de lectura','Acuses de lectura','ACK',[
        ('Company_Policy','Política','MasterDetail',('Company_Policy','Acknowledgements')),('Employee','Empleado','Lookup',('Employee','PolicyAcknowledgements')),('Key','Clave de acuse','Key',80),('Accepted_At','Fecha de aceptación','DateTime'),('Accepted_By','Registrado por','Lookup',('User','PolicyAcknowledgements')),('Method','Método','Picklist','Usuario_SF Delegado_Lider_PIN')]),
    'Vacation_Policy_Rule': ('Banda de vacaciones','Bandas de vacaciones','VAC',[
        ('Country_Code','País','Text',5),('Min_Years','Desde (años)','Number',(3,0)),('Max_Years','Hasta (años)','Number',(3,0)),('Entitled_Days','Días de vacaciones','Number',(4,0)),('Is_Active','Activa','Checkbox',True),('Key','Clave de banda','Key',80)])}

for obj,(label,plural,prefix,fields) in MODEL.items():
    sharing = 'ControlledByParent' if any(row[2]=='MasterDetail' for row in fields) else 'Private'
    name = (tag('displayFormat',prefix+'-{000000}') if prefix else '')+tag('label',label)+tag('type','AutoNumber' if prefix else 'Text')
    xml(f'objects/{api(obj)}/{api(obj)}.object-meta.xml','CustomObject',tag('deploymentStatus','Deployed')+tag('enableReports',True)+tag('externalSharingModel',sharing)+tag('label',label)+'<nameField>'+name+'</nameField>'+tag('pluralLabel',plural)+tag('sharingModel',sharing))
    for definition in fields:
        field(obj,*definition)

for name,label in [('Enable_Attendance_Module','Habilitar asistencia'),('Enable_Payroll_Module','Habilitar nómina')]:
    field('Policy_Config',name,label,'Checkbox',False)
field('Asset_Assignment','Commercial_Value','Valor comercial','Currency',(14,2))
field('Asset_Assignment','Condition','Condición del equipo','Text',255)
field('Company_Policy','Publication_Level','Nivel interno de publicación','Number',(1,0))

texts = {'HDR_REQUESTS':'Solicitudes RH','HDR_POLICIES':'Políticas','HDR_DISCIPLINE':'Relaciones laborales y disciplina','HDR_BRAND':'Empresa y branding','HDR_MODULES':'Módulos opcionales','HDR_RULES':'Políticas de vacaciones','HDR_APPROVAL':'Aprobación de contratos y alertas','HDR_LETTER':'Constancia laboral','HDR_RECEIPT':'Carta responsiva de activos','LBL_SALARY':'Incluir salario','LBL_SIGNATURE':'Nombre y firma de la persona trabajadora','MSG_LETTER':'Se hace constar la relación laboral de la persona identificada a continuación.','MSG_RECEIPT':'Recibí los siguientes activos para el desempeño de mis funciones y me comprometo a su cuidado y devolución.','BTN_SEND':'Enviar por correo','BTN_DOWNLOAD':'Descargar PDF','MSG_SENT':'Documento enviado al correo del expediente.','ERR_ACCESS':'No tiene acceso a esta operación de RH.','ERR_DATA':'Revise los datos y la vigencia del registro.','ERR_MAIL':'No fue posible emitir el documento al correo del expediente.','BTN_REQUEST':'Crear solicitud','BTN_ACCEPT':'Registrar acuse','BTN_PUBLISH':'Publicar política','LBL_KPI':'Acuses de empleados activos / plantilla activa','LBL_EVIDENCE':'Evidencia privada','BTN_RULE':'Nueva banda','BTN_DELETE':'Eliminar','BTN_REVIEW':'Pasar a revisión','LBL_PROPOSAL':'Nuevo domicilio, teléfono o correo','ERR_DUPLICATE':'Ya existe un acuse para esta persona y versión.','ERR_BAND':'Revise el país, los días y los rangos de antigüedad; las bandas activas no se pueden solapar.','LBL_DOCUMENT':'Documento','MSG_SAVED':'Cambio guardado.','BTN_DISCIPLINE':'Registrar acta','MSG_EMPTY':'No hay registros.','LBL_ATTACHMENT':'Documento PDF','BTN_OPEN':'Abrir registro','LBL_NOTES':'Notas de resolución','LBL_EMPLOYEE':'Empleado','LBL_POLICY':'Política','LBL_NEW':'Nuevo registro','LBL_COUNTRY':'País','LBL_POSITION':'Puesto','LBL_DEPARTMENT':'Departamento','LBL_HIRE':'Fecha de ingreso','LBL_SALARY':'Salario','LBL_INCLUDE_SALARY':'Incluir salario','LBL_ASSET':'Equipo','LBL_SERIAL':'Serie','LBL_VALUE':'Valor comercial','LBL_CONDITION':'Condición','MSG_BODY':'Se adjunta el documento laboral solicitado.','LBL_ACTIVE':'Activa','LBL_ROLE_LEGAL':'Relaciones laborales confidenciales'}


def mutate(path, fragments, remove=()):
    source = (BASE/path).read_text(encoding='utf-8')
    doc = minidom.parseString(source)
    root = doc.documentElement
    changed = False
    for (kind,key,identity), fragment in [*((item,None) for item in remove), *fragments.items()]:
        nodes = [node for node in root.childNodes if node.nodeType == node.ELEMENT_NODE]
        found = [node for node in nodes if node.tagName==kind and (node.getElementsByTagName(key)[0] if key else node).firstChild.nodeValue==identity]
        assert len(found)<=1, (path,identity)
        if fragment is None:
            if found:
                indent = found[0].previousSibling
                if indent is not None and indent.nodeType == indent.TEXT_NODE and not indent.data.strip():
                    root.removeChild(indent)
                root.removeChild(found[0]); changed = True
            continue
        new = doc.importNode(minidom.parseString(fragment).documentElement,True)
        if found:
            if found[0].toxml()==new.toxml():
                continue
            root.replaceChild(new,found[0])
        else:
            before = next((node for node in nodes if node.tagName>kind),None)
            root.insertBefore(new,before); root.insertBefore(doc.createTextNode('\n    '),before)
        changed = True
    if changed:
        store(path,HEADER+root.toxml()+'\n')


mutate('labels/CustomLabels.labels-meta.xml',{('labels','fullName','HR_CORE_'+key):'<labels>'+tag('fullName','HR_CORE_'+key)+tag('language','es')+tag('protected',False)+tag('shortDescription','HR_CORE_'+key)+tag('value',value)+'</labels>' for key,value in texts.items()})
store('lwc/hrEnterpriseUi/coreLabels.js',''.join(f"import {key} from '@salesforce/label/c.HR_CORE_{key}';\n" for key in texts)+'export const core = {\n    '+',\n    '.join(texts)+'\n};\n')

plan('Modules','Policy_Config','Id Key Enable_Attendance_Module Enable_Payroll_Module','HR_Key__c IN :keys',2)
plan('BandLocks','Policy_Config','Id Key','HR_Key__c IN :keys',501)
plan('Service','Service_Request','Id Name Employee Requested_By Request_Type Details Proposed_Value Status Resolution_Notes Resolved_By Resolved_Date','Id = :entry',1)
plan('Requests','Service_Request','Id Name Employee Request_Type Details Proposed_Value Status Resolution_Notes','HR_Employee__c IN :ids',1001,'CreatedDate DESC')
plan('PolicyList','Company_Policy','Id Name Version Category Publish_Date Is_Mandatory Is_Active Summary','HR_Is_Active__c = :active AND HR_Publish_Date__c <= :today',501,'HR_Publish_Date__c DESC')
plan('Policy','Company_Policy','Id Name Version Is_Active Publish_Date','Id = :entry',1)
plan('PolicyNames','Company_Policy','Id Name Version Is_Active Summary','Name IN :names',201)
plan('Acks','Employee_Policy_Ack','Id Employee Accepted_At Method','HR_Company_Policy__c = :entry AND HR_Employee__c IN :ids',5001)
plan('Staff','Employee','Id Name First_Name Last_Name','HR_Status__c = :active',5001,'Name ASC')
plan('Employee','Employee','Id First_Name Last_Name Email Hire_Date Position Department Branch Status','Id = :entry',1)
plan('ActiveEmployee','Employee','Id','Id = :entry AND HR_Status__c = :active',1)
for kind,obj,cols,where in [('Links','ContentDocumentLink','ContentDocumentId','LinkedEntityId = :entry'),('Files','ContentDocument','Id,Title,FileType','Id IN :ids')]:
    catalog('Query_Config','CorePolicy'+kind,{'Object_API_Name__c':obj,'Fields_CSV__c':cols,'Where_Clause__c':where,'Query_Limit__c':501,'Is_Active__c':True})
plan('LetterSalary','Employee','Id Current_Salary','Id = :entry',1)
for obj in ('Position','Department'):
    plan(obj,obj,'Id Name','Id = :entry',1)
plan('Assets','Asset_Assignment','Id Name Serial_Number Commercial_Value Condition','HR_Employee__c = :entry AND HR_Status__c = :stage',501,'Name ASC')
plan('Acts','Disciplinary_Action','Id Name Incident_Date Action_Type Status','HR_Employee__c = :entry',501,'HR_Incident_Date__c DESC')
plan('Rules','Vacation_Policy_Rule','Id Country_Code Min_Years Max_Years Entitled_Days Is_Active Key','HR_Country_Code__c = :country',501,'HR_Min_Years__c ASC')
plan('Bands','Vacation_Policy_Rule','Id Country_Code Min_Years Max_Years Entitled_Days Key','HR_Country_Code__c IN :countries AND HR_Is_Active__c = :active',2001)
config('CoreStates',{'open':'Abierta','review':'En_Revision','yes':'Aprobada','no':'Rechazada','letter':'Constancia_Laboral','address':'Cambio_Domicilio','contact':'Cambio_Telefono_Correo','own':'Usuario_SF','delegate':'Delegado_Lider_PIN'})
config('CoreCountry','MX')
config('AuditApprove','APPROVE')
config('CoreRoles',{'admin':'HR_Admin_PS','leader':'HR_Gerente_PS','employee':'HR_Empleado_PS','legal':'HR_Legal_Confidential_PS'})
for low,high,days in [(year,year,10+2*year) for year in range(1,6)]+[(year,year+4,22+2*((year-6)//5)) for year in range(6,101,5)]:
    catalog('Vacation_Policy',f'MX_{low:03}_{high:03}',{'Country_Code__c':'MX','Min_Years__c':low,'Max_Years__c':high,'Entitled_Days__c':days,'Is_Active__c':True})

tab_defs = {'HR_Core_Requests':('Solicitudes RH','hrServiceRequests'), 'HR_Core_Policies':('Políticas','hrPolicyCenter')}
for tab,(label,bundle) in tab_defs.items():
    xml('tabs/'+tab+'.tab-meta.xml','CustomTab',tag('label',label)+tag('lwcComponent',bundle)+tag('motif','Custom19: Wrench'))
    xml(f'lwc/{bundle}/{bundle}.js-meta.xml','LightningComponentBundle',tag('apiVersion','68.0')+tag('isExposed',True)+tag('masterLabel',label)+'<targets>'+tag('target','lightning__Tab')+'</targets>')
xml('tabs/HR_Asset_Assignment__c.tab-meta.xml','CustomTab',tag('customObject',True)+tag('motif','Custom19: Wrench'))
for bundle in ('hrCoreDocuments','hrCoreDiscipline','hrVacationRules'):
    xml(f'lwc/{bundle}/{bundle}.js-meta.xml','LightningComponentBundle',tag('apiVersion','68.0')+tag('isExposed',False))
for cls in ('HR_ServiceRequestService','HR_CompanyPolicyService','HR_CoreDocuments','HR_EmploymentLetterPDFController','HR_AssetReceiptPDFController','HR_UserRoleAdminService','HR_VacationRuleService','HR_InstallHandler'):
    for folder,suffix in [('oleada2_operacion',''),('tests','_Test')]:
        xml(f'classes/{folder}/{cls}{suffix}.cls-meta.xml','ApexClass',tag('apiVersion','68.0')+tag('status','Active'))
for obj,short,handler in [('Service_Request','ServiceRequest','HR_ServiceRequestService'),('Disciplinary_Action','Discipline','HR_ServiceRequestService'),('Company_Policy','CompanyPolicy','HR_CompanyPolicyService'),('Policy_Ack','PolicyAck','HR_CompanyPolicyService'),('Vacation_Policy_Rule','VacationRule','HR_VacationRuleService')]:
    name='HR_'+short+'Trigger'
    store(f'triggers/{name}.trigger',f'trigger {name} on {api(obj)} (before insert, before update, before delete) {{\n    HR_TriggerDispatcher.run({api(obj)}.SObjectType);\n}}\n')
    xml(f'triggers/{name}.trigger-meta.xml','ApexTrigger',tag('apiVersion','68.0')+tag('status','Active'))
    for event in ('BEFORE_INSERT','BEFORE_UPDATE','BEFORE_DELETE'):
        catalog('Runtime_Handler',short+event.title().replace('_',''),{'Event_Key__c':api(obj)+'.'+event,'Apex_Class_Name__c':handler,'Execution_Order__c':10,'Is_Active__c':True})
xml('sharingRules/HR_Company_Policy__c.sharingRules-meta.xml','SharingRules','<sharingCriteriaRules>'+tag('fullName','HR_Published_Internal')+tag('accessLevel','Read')+tag('label','Políticas vigentes para personal interno')+'<sharedTo><allInternalUsers/></sharedTo><criteriaItems>'+tag('field',api('Publication_Level'))+tag('operation','equals')+tag('value','1')+'</criteriaItems></sharingCriteriaRules>')
xml('classes/tests/HR_Disciplinary_Action_Test.cls-meta.xml','ApexClass',tag('apiVersion','68.0')+tag('status','Active'))
for page,label in [('HR_EmploymentLetterPDF',texts['HDR_LETTER']),('HR_AssetReceiptPDF',texts['HDR_RECEIPT'])]:
    xml(f'pages/{page}.page-meta.xml','ApexPage',tag('apiVersion','68.0')+tag('availableInTouch',False)+tag('confirmationTokenRequired',False)+tag('label',label))

optional = {'HR_Kiosk':'Kiosk','HR_Attendance_Matrix':'Kiosk','HR_Payroll':'Nomina','HR_Payroll_Period__c':'Nomina'}
for key,label in [('Attendance','Activar superficies de asistencia'),('Payroll','Activar superficies de nómina')]:
    xml(f'customPermissions/HR_Use_{key}_Module.customPermission-meta.xml','CustomPermission',tag('isLicensed',False)+tag('label',label))
for role in ('Admin','Gerente','Empleado','Legal_Confidential','Nomina','Kiosk'):
    path=f'permissionsets/HR_{role}_PS.permissionset-meta.xml'
    if role=='Legal_Confidential' and not (BASE/path).exists():
        xml(path,'PermissionSet',tag('hasActivationRequired',False)+tag('label',texts['LBL_ROLE_LEGAL']))
    fragments={}

    def grant(kind,key,identity,body):
        fragments[kind,key,identity]=f'<{kind}>{body}</{kind}>'

    def fields(obj,names,write):
        for name in names:
            full=api(obj)+'.'+api(name)
            grant('fieldPermissions','field',full,tag('editable',write)+tag('field',full)+tag('readable',True))

    def crud(obj,rights):
        full=api(obj)
        grant('objectPermissions','object',full,''.join(tag(key,value in rights) for key,value in [('allowCreate','c'),('allowDelete','d'),('allowEdit','e'),('allowRead','r')])+tag('modifyAllRecords',False)+tag('object',full)+tag('viewAllRecords',False))

    standard=role in ('Admin','Gerente','Empleado'); admin=role=='Admin'; legal=role=='Legal_Confidential'
    if role in ('Kiosk','Nomina'):
        key='HR_Use_'+('Attendance' if role=='Kiosk' else 'Payroll')+'_Module'
        grant('customPermissions','name',key,tag('enabled',True)+tag('name',key))
    tabs={tab for tab,owner in optional.items() if owner==role}
    if standard:
        tabs.update([*tab_defs,api('Asset_Assignment')])
        fields('Policy_Config',['Enable_Attendance_Module','Enable_Payroll_Module'],admin)
        fields('Asset_Assignment',['Commercial_Value','Condition'],admin)
        crud('Employee_Policy_Ack','rc');fields('Employee_Policy_Ack',['Key','Accepted_By','Accepted_At','Method'],False)
    for tab in tabs:
        grant('tabSettings','tab',tab,tag('tab',tab)+tag('visibility','Visible'))
    for obj,(_,_,_,defs) in MODEL.items():
        if obj=='Policy_Ack' and standard and not admin:
            crud(obj,'')
            continue
        if not (admin or (legal and obj=='Disciplinary_Action') or (standard and obj in ('Company_Policy','Service_Request'))):
            continue
        rights={'Disciplinary_Action':'rce','Service_Request':'rce' if admin else 'rc','Company_Policy':'rce' if admin else 'r','Policy_Ack':'rc','Vacation_Policy_Rule':'rced'}[obj]
        crud(obj,rights)
        for definition in defs:
            name,_,typ=definition[:3]
            if typ=='MasterDetail' or len(definition)==5 and definition[4]:
                continue
            writable='c' in rights
            if obj=='Policy_Ack' and name!='Employee' or obj=='Service_Request' and name in ('Requested_By','Resolved_By','Resolved_Date'):
                writable=False
            if obj=='Service_Request' and not admin and name in ('Status','Resolution_Notes'):
                writable=False
            fields(obj,[name],writable)
    if legal:
        crud('Employee','r');fields('Employee',['First_Name','Last_Name'],False)
    classes = (['HR_PolicyService','HR_ServiceRequestService','HR_CompanyPolicyService','HR_CoreDocuments','HR_EmploymentLetterPDFController','HR_AssetReceiptPDFController'] if standard else []) + (['HR_UserRoleAdminService','HR_VacationRuleService'] if admin else [])
    if legal:
        classes+=['HR_ServiceRequestService']
    for cls in classes:
        grant('classAccesses','apexClass',cls,tag('apexClass',cls)+tag('enabled',True))
    if standard:
        for page in ('HR_EmploymentLetterPDF','HR_AssetReceiptPDF'):
            grant('pageAccesses','apexPage',page,tag('apexPage',page)+tag('enabled',True))
    mutate(path,fragments,[('tabSettings','tab',tab) for tab,owner in optional.items() if owner!=role])