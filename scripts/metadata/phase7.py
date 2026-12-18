"""Materialize the Phase 7 DX catalog; --check detects drift without writing."""
import json
import sys
from pathlib import Path
from xml.dom import minidom
from xml.sax.saxutils import escape

BASE = Path(__file__).resolve().parents[2] / 'force-app/main/default'
CHECK = '--check' in sys.argv
NS = 'http://soap.sforce.com/2006/04/metadata'
HEADER = '<?xml version="1.0" encoding="UTF-8"?>\n'
PREFIX = 'HR_'


def api(name):
    return PREFIX + name + '__c'


def tag(name, text):
    return f'<{name}>{escape(str(text))}</{name}>'


def store(path, body):
    path = BASE / path
    if path.exists() and path.read_text(encoding='utf-8') == body:
        return
    if CHECK:
        raise ValueError(f'Metadata pendiente: {path.name}')
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body, encoding='utf-8', newline='\n')


def xml(path, root, body, extra=''):
    store(path, HEADER + f'<{root} xmlns="{NS}"{extra}>\n' + body + f'\n</{root}>\n')


def children(node):
    return [child for child in node.childNodes if child.nodeType == child.ELEMENT_NODE]


def extend(path, additions):
    original = (BASE / path).read_text(encoding='utf-8')
    doc = minidom.parseString(original)
    root = doc.documentElement
    changed = False
    for kind, key, value, fragment in additions:
        for node in children(root):
            if node.tagName != kind:
                continue
            names = [entry for entry in children(node) if entry.tagName == key] if key else [node]
            if any(entry.firstChild and entry.firstChild.nodeValue == value for entry in names):
                break
        else:
            if CHECK:
                raise ValueError(f'{path}: {value}')
            before = next((node for node in children(root) if node.tagName > kind), None)
            new = doc.importNode(minidom.parseString(fragment).documentElement, True)
            root.insertBefore(new, before)
            root.insertBefore(doc.createTextNode('\n    '), before)
            changed = True
    if changed:
        store(path, original[:original.index('<'+root.tagName)] + root.toxml() + '\n')


def object_def(name, label, plural, model):
    obj = api(name)
    parts = tag('deploymentStatus','Deployed')+tag('enableReports','true')+tag('label',label)
    parts += '<nameField>'+tag('displayFormat',name[:3].upper()+'-{00000}')+tag('label',label)+tag('type','AutoNumber')+'</nameField>'
    xml(f'objects/{obj}/{obj}.object-meta.xml','CustomObject',parts+tag('pluralLabel',plural)+tag('sharingModel',model))


def field(obj, name, label, kind, arg=None):
    full = api(name)
    spec = {'fullName': full, 'label': label, 'type': kind}
    if kind in ('Number','Currency'):
        spec.update(precision=16, scale=arg or 0)
    if kind=='Text': spec['length']=arg or 80
    if kind=='LongTextArea': spec.update(length=2000,visibleLines=3)
    if kind=='Checkbox': spec['defaultValue']='false'
    if kind=='Unique': spec.update(type='Text', length=80, unique='true', externalId='true')
    if kind in ('Lookup','MasterDetail'):
        target,rel=arg
        spec.update(referenceTo=target,relationshipLabel=label,relationshipName='HR_'+rel)
        if kind=='Lookup':spec['deleteConstraint']='SetNull' if target=='User' else 'Restrict'
    body=''.join(tag(key,spec[key]) for key in ['fullName','defaultValue','deleteConstraint','externalId','label','length','precision','referenceTo','relationshipLabel','relationshipName','scale','type','unique','visibleLines'] if key in spec)
    if kind=='Picklist':
        body+='<valueSet><restricted>true</restricted><valueSetDefinition><sorted>false</sorted>'+''.join('<value>'+tag('fullName',value)+tag('default',str(index==0).lower())+tag('label',value.replace('_',' '))+'</value>' for index,value in enumerate(arg))+'</valueSetDefinition></valueSet>'
    if kind=='MasterDetail' and obj in ('Contract_Approval','Receipt_Dispatch'):body+=tag('writeRequiresMasterRead','true')
    xml(f'objects/{api(obj)}/fields/{full}.field-meta.xml','CustomField',body)


def cmdt(typ, key, values):
    body=tag('label',key)+tag('protected','false')
    for name,value in values.items():
        datatype='boolean' if isinstance(value,bool) else 'double' if isinstance(value,int) else 'string'
        text=str(value).lower() if isinstance(value,bool) else str(value)
        body+='\n<values>'+tag('field',name)+f'<value xsi:type="xsd:{datatype}">{escape(text)}</value></values>'
    xml(f'customMetadata/HR_{typ}.{key}.md-meta.xml','CustomMetadata',body,' xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema"')


def query(key,obj,fields,where,limit,order=None):
    if len(fields)>=255:raise ValueError(key)
    values={'Object_API_Name__c':obj,'Fields_CSV__c':fields,'Where_Clause__c':where,'Query_Limit__c':limit,'Is_Active__c':True}
    if order:values['Order_By__c']=order
    cmdt('Query_Config',key,values)


def config(key,value):
    cmdt('System_Config',key,{'Config_Key__c':key,'Config_Value__c':value,'Module__c':'Operacion','Is_Active__c':True})


def labels(items):
    extend('labels/CustomLabels.labels-meta.xml',[('labels','fullName',key,'<labels>'+tag('fullName',key)+tag('language','es')+tag('protected','false')+tag('shortDescription',key)+tag('value',value)+'</labels>') for key,value in items.items()])


def permissions(role, obj=None, access='', reads=(), writes=(), classes=(), tabs=()):
    blocks=[]
    if obj:
        fields=set(reads)|set(writes)
        for name in sorted(fields):
            qualified=api(obj)+'.'+api(name)
            blocks.append(('fieldPermissions','field',qualified,'<fieldPermissions>'+tag('editable',str(name in writes).lower())+tag('field',qualified)+tag('readable','true')+'</fieldPermissions>'))
        if access:
            body=''.join(tag(k,str(v in access).lower()) for k,v in [('allowCreate','c'),('allowDelete','d'),('allowEdit','e'),('allowRead','r')])+tag('modifyAllRecords','false')+tag('object',api(obj))+tag('viewAllRecords','false')
            blocks.append(('objectPermissions','object',api(obj),'<objectPermissions>'+body+'</objectPermissions>'))
    for name in classes:blocks.append(('classAccesses','apexClass',name,'<classAccesses>'+tag('apexClass',name)+tag('enabled','true')+'</classAccesses>'))
    for name in tabs:blocks.append(('tabSettings','tab',name,'<tabSettings>'+tag('tab',name)+tag('visibility','Visible')+'</tabSettings>'))
    extend(f'permissionsets/HR_{role}_PS.permissionset-meta.xml',blocks)


def bundle(name,label,target='lightning__RecordPage',obj=None):
    config_xml='<targetConfigs><targetConfig targets="'+target+'">'+('<objects>'+tag('object',api(obj))+'</objects>' if obj else '')+'<supportedFormFactors><supportedFormFactor type="Large"/><supportedFormFactor type="Small"/></supportedFormFactors></targetConfig></targetConfigs>' if obj else ''
    xml(f'lwc/{name}/{name}.js-meta.xml','LightningComponentBundle',tag('apiVersion','68.0')+tag('isExposed','true')+tag('masterLabel',label)+'<targets>'+tag('target',target)+'</targets>'+config_xml)


policy={'Key':('Clave empresa y país','Unique'),'Country':('País','Text',2),'Tolerance_Minutes':('Tolerancia de entrada (min)','Number'),'Absence_Cutoff_Minutes':('Corte de falta (min)','Number'),'Max_Lunch_Minutes':('Máximo de comida (min)','Number'),'Tardies_Per_Absence':('Retardos por falta','Number'),'Absence_Penalty_Type':('Tipo de sanción','Picklist',['Porcentaje_Salario_Diario','Monto_Fijo']),'Absence_Penalty_Value':('Valor de sanción','Number',2),'Department_Stage':('Aprobación departamental','Checkbox'),'HR_Stage':('Aprobación de RH','Checkbox'),'Director_Stage':('Aprobación de dirección','Checkbox'),'Notify_Internal':('Notificar en Salesforce','Checkbox'),'Notify_Email':('Habilitar correo','Checkbox'),'Geo_Enabled':('Geocerca activa','Checkbox'),'Max_Pin_Failures':('Intentos de PIN','Number'),'HR_User':('Aprobador de RH','Lookup',('User','PolicyHR')),'Director_User':('Aprobador de dirección','Lookup',('User','PolicyDirector'))}
approval={'Contract':('Contrato','MasterDetail',(api('Contract'),'Approvals')),'Approver_User':('Usuario aprobador','Lookup',('User','ApprovalUsers')),'Approver_Email':('Correo del aprobador','Email'),'Role_Label':('Función','Text'),'Sequence':('Orden','Number'),'Status':('Decisión','Picklist',['Pendiente','Aprobado','Rechazado']),'Observations':('Observaciones','LongTextArea'),'Decision_Date':('Fecha de decisión','DateTime'),'Notice_Sent':('Alerta interna aceptada','Checkbox'),'Email_Sent':('Correo aceptado','Checkbox')}
contract={'Approval_Status':('Estado de aprobación','Picklist',['Sin_Enviar','En_Aprobacion','Aprobado','Rechazado']),'Proposed_Salary':('Salario oficial propuesto','Currency',2),'Submitted_By':('Solicitante','Lookup',('User','SubmittedContracts'))}
policy['Country']=('País','Text',5)
contract['Notice_Type']=('Referencia interna de aviso','Text',18)
object_def('Policy_Config','Política de RH','Políticas de RH','Read')
object_def('Contract_Approval','Aprobación de contrato','Aprobaciones de contrato','ControlledByParent')
for obj,catalog in [('Policy_Config',policy),('Contract_Approval',approval),('Contract',contract),('Branch',{'Country':('País de política','Text',5)})]:
    for name,definition in catalog.items():field(obj,name,*definition)
config('PolicyDefaults',json.dumps({'tolerance':10,'cutoff':60,'lunch':60,'tardies':3,'penalty':0,'type':'Porcentaje_Salario_Diario','internal':True,'email':False,'manager':False,'hr':False,'director':False},separators=(',',':')))
config('PolicyTokens',json.dumps({'ontime':'Puntual','tolerance':'En_Tolerancia','late':'Retardo','absent':'Falta','missing':'Omision_Registro','vacation':'Vacaciones','remote':'HomeOffice','excused':'Justificado','fixed':'Monto_Fijo','concept':'AUS_ACUM'},separators=(',',':')))
config('ApprovalTokens',json.dumps({'draft':'Sin_Enviar','open':'En_Aprobacion','yes':'Aprobado','no':'Rechazado','pending':'Pendiente','notice':'HR_Contract_Decision'},separators=(',',':')))
def select(names):return ','.join(['Id']+[api(x) for x in names])
scope='HR_Key__c IN :keys'
query('PolicyTimes',api('Policy_Config'),select(['Key','Country','Tolerance_Minutes','Absence_Cutoff_Minutes','Max_Lunch_Minutes','Geo_Enabled','Max_Pin_Failures'])+',CreatedDate',scope,201)
query('PolicyPay',api('Policy_Config'),select(['Key','Tardies_Per_Absence','Absence_Penalty_Type','Absence_Penalty_Value']),scope,201)
query('PolicyFlow',api('Policy_Config'),select(['Key','Department_Stage','HR_Stage','Director_Stage','Notify_Internal','Notify_Email','HR_User','Director_User']),scope,201)
query('PolicySites',api('Branch'),select(['Country']),'Id IN :ids',201)
query('PolicyStaff',api('Employee'),select(['Branch','Department','User']),'Id IN :ids',201)
for role in ['Admin','Empleado','Gerente','Nomina','Kiosk']:
    reads=list(policy) if role=='Admin' else ['Key','Country','Tolerance_Minutes','Absence_Cutoff_Minutes','Max_Lunch_Minutes','Geo_Enabled','Max_Pin_Failures']
    if role=='Nomina':reads+=['Tardies_Per_Absence','Absence_Penalty_Type','Absence_Penalty_Value']
    if role in ['Empleado','Gerente','Nomina']:reads+=['Department_Stage','HR_Stage','Director_Stage','Notify_Internal','Notify_Email','HR_User','Director_User']
    permissions(role,'Policy_Config','rce' if role=='Admin' else 'r',reads,list(policy) if role=='Admin' else ())
    permissions(role,'Branch',reads=['Country'],writes=['Country'] if role=='Admin' else [])
for role in ['Admin','Gerente','Nomina','Empleado']:
    permissions(role,'Contract',reads=list(contract) if role in ['Admin','Nomina'] else ['Approval_Status','Submitted_By','Notice_Type'],writes=list(contract) if role=='Admin' else [])
labels({'HR_ORG_HDR_POLICY':'Configuración RH','HR_ORG_ERR_POLICY':'Revise la política de RH, sus límites y los aprobadores obligatorios.','HR_ORG_MSG_POLICY':'Política guardada.','HR_NOM_LBL_PENALTY':'Descuento por faltas y retardos acumulados','HR_APR_ERR_CONTRACT':'La operación no está permitida para este contrato o esta etapa.','HR_APR_LBL_MANAGER':'Gerente de Departamento','HR_APR_LBL_HR':'Recursos Humanos','HR_APR_LBL_DIRECTOR':'Dirección General','HR_APR_LBL_EXTRA':'Aprobador adicional','HR_APR_HDR_CONTRACT':'Aprobación de contrato','HR_APR_MSG_CONTRACT':'Se actualizó el trámite de aprobación de un contrato.','HR_ASI_MSG_MISSING':'Sin registro','HR_ASI_LBL_EXCESS':'Comida fuera del límite','HR_ASI_HDR_MONTH':'Asistencias del mes','HR_ASI_HDR_TARDIES':'Retardos del mes','HR_NOM_HDR_LAST':'Último recibo','HR_EMP_BTN_SEND_RECEIPT':'Enviar recibo al empleado','HR_VAC_BTN_EMAIL':'Enviar comprobante por correo','HR_EMP_MSG_MAIL':'Salesforce aceptó el envío al correo registrado del empleado.','HR_EMP_ERR_MAIL':'No fue posible enviar el documento. Revise permisos, destinatario y política de correo.'})
for name,text in [('En_Tolerancia','En tolerancia'),('Omision_Registro','Omisión de registro'),('Vacaciones','Vacaciones')]:
    path=BASE/'objects/HR_Attendance_Log__c/fields/HR_Status__c.field-meta.xml';body=path.read_text(encoding='utf-8')
    if tag('fullName',name) not in body:store(path,body.replace('</valueSetDefinition>','<value>'+tag('fullName',name)+tag('default','false')+tag('label',text)+'</value>\n        </valueSetDefinition>'))
bundle('hrAdminSettings','Configuración RH','lightning__Tab')
xml('tabs/HR_Settings.tab-meta.xml','CustomTab',tag('label','Configuración RH')+tag('lwcComponent','hrAdminSettings')+tag('motif','Custom19: Wrench'))
extend('applications/HR_People.app-meta.xml',[('tabs',None,'HR_Settings',tag('tabs','HR_Settings'))]);permissions('Admin',tabs=['HR_Settings'])


def apex(folder,name):xml(f'classes/{folder}/{name}.cls-meta.xml','ApexClass',tag('apiVersion','68.0')+tag('status','Active'))
def handler(obj,name,klass,events):
    for event in events:
        cmdt('Runtime_Handler',name+event.title().replace('_',''),{'Event_Key__c':api(obj)+'.'+event,'Apex_Class_Name__c':klass,'Execution_Order__c':10,'Is_Active__c':True})
    xml(f'triggers/{name}.trigger-meta.xml','ApexTrigger',tag('apiVersion','68.0')+tag('status','Active'))
    store(f'triggers/{name}.trigger','trigger '+name+' on '+api(obj)+' ('+', '.join(event.lower().replace('_',' ') for event in events)+') {\n    HR_TriggerDispatcher.run('+api(obj)+'.SObjectType);\n}\n')
apex('oleada2_operacion','HR_PolicyService');permissions('Admin',classes=['HR_PolicyService']);handler('Policy_Config','HR_PolicyTrigger','HR_PolicyService',['BEFORE_INSERT','BEFORE_UPDATE','AFTER_INSERT','AFTER_UPDATE'])

def project(plan,fields):
    path=BASE/f'customMetadata/HR_Query_Config.{plan}.md-meta.xml';body=path.read_text(encoding='utf-8');doc=minidom.parseString(body)
    for pair in doc.getElementsByTagName('values'):
        if pair.getElementsByTagName('field')[0].firstChild.nodeValue=='Fields_CSV__c':
            current=pair.getElementsByTagName('value')[0].firstChild.nodeValue;merged=current.split(',')
            for name in fields:
                if name not in merged:merged.append(name)
            result=','.join(merged);assert len(result)<255;store(path,body.replace('>'+current+'<','>'+result+'<'));return
    raise ValueError(plan)
for plan in ['BranchById','KioskBranches']:project(plan,[api('Country')])
project('PayrollMarks',[api('Status')]);project('PayrollStaff',[api('Branch')]);project('EnterpriseAttendance',[api('Lunch_Out'),api('Lunch_In'),api('Lunch_Excess')]);project('KioskDay',[api('Lunch_Excess')]);
for name,label in [('Four_Required','Jornada de cuatro marcajes'),('Lunch_Excess','Comida fuera del límite')]:field('Attendance_Log',name,label,'Checkbox')
for role in ['Admin','Empleado','Gerente','Nomina','Kiosk']:permissions(role,'Attendance_Log',reads=['Four_Required','Lunch_Excess'],writes=['Four_Required','Lunch_Excess'] if role in ['Admin','Empleado','Kiosk'] else [])
query('ExportConcepts',api('Payroll_Line'),select(['Payroll_Receipt','Concept_Name','Line_Type','Total_Amount']),'HR_Payroll_Receipt__c IN :ids',5001,'HR_Payroll_Receipt__c')

field('Contract_Approval','Outcome','Resultado interno','Text',40)
query('ApprovalHeader',api('Contract'),select(['Employee','Approval_Status','Submitted_By','Status','Notice_Type']),'Id = :recordId',1)
query('ApprovalQueue',api('Contract_Approval'),select(['Contract','Approver_User','Approver_Email','Role_Label','Sequence','Status','Observations','Decision_Date','Notice_Sent','Email_Sent']),'HR_Contract__c = :recordId',201,'HR_Sequence__c ASC')
query('ApprovalOrg',api('Employee'),select(['Branch','Department']),'Id IN :ids',201)
query('ApprovalManager',api('Department'),select(['Manager']),'Id = :recordId',1)
query('ApprovalIdentity',api('Employee'),select(['User','Email']),'Id = :recordId',1)
query('ApprovalUsers','User','Id,IsActive','Id IN :ids AND IsActive = :active',201)
apex('oleada1_core_hr','HR_ContractApprovalService');handler('Contract_Approval','HR_ApprovalTrigger','HR_ContractApprovalService',['BEFORE_INSERT','BEFORE_UPDATE','BEFORE_DELETE'])
for role in ['Admin','Gerente','Empleado','Nomina']:
    permissions(role,'Contract','r' if role in ['Gerente','Empleado'] else '',reads=['Approval_Status','Submitted_By','Status'])
    permissions(role,'Contract_Approval','rce' if role=='Admin' else 're',reads=[n for n in approval if n!='Contract'],writes=[n for n in approval if n!='Contract'] if role=='Admin' else ['Observations','Status','Decision_Date','Notice_Sent','Email_Sent'],classes=['HR_ContractApprovalService'])
xml('notificationtypes/HR_Contract_Decision.notiftype-meta.xml','CustomNotificationType',tag('customNotifTypeName','HR_Contract_Decision')+tag('desktop','true')+tag('masterLabel','Decisión de contrato RH')+tag('mobile','true'))
config('ApprovalMax','20');labels({'HR_APR_BTN_SUBMIT':'Enviar a aprobación','HR_APR_BTN_ADD':'Agregar aprobador','HR_APR_BTN_REASSIGN':'Reasignar con motivo','HR_APR_LBL_OBSERVATIONS':'Observaciones o motivo','HR_APR_LBL_USER':'Usuario aprobador','HR_APR_LBL_EMAIL':'Correo de aprobador externo','HR_APR_LBL_PROPOSAL':'Salario oficial propuesto','HR_APR_LBL_ROUTE':'Secuencia de aprobación','HR_APR_BTN_REMOVE':'Quitar aprobador','HR_APR_LBL_SENT':'Alertas aceptadas'})

def connector(target):return '<connector>'+tag('targetReference',target)+'</connector>' if target else ''
def ref(value):return '<value>'+tag('elementReference',value)+'</value>'
def right(value):return '<rightValue>'+tag('elementReference',value)+'</rightValue>'
def assignment(name,value):return '<inputAssignments>'+tag('field',name)+ref(value)+'</inputAssignments>'
def node(name,label):return tag('name',name)+tag('label',label)+tag('locationX',0)+tag('locationY',0)
def update(name,label,obj,record,fields,target=None):return '<recordUpdates>'+node(name,label)+connector(target)+tag('filterLogic','and')+'<filters>'+tag('field','Id')+tag('operator','EqualTo')+ref(record)+'</filters>'+''.join(assignment(field,value) for field,value in fields)+tag('object',obj)+'</recordUpdates>'
parent='$Record.HR_Contract__r.';staff=parent+'HR_Employee__r.';salary=parent+'HR_Proposed_Salary__c'
decision='<decisions>'+node('Decision','Resultado')+tag('defaultConnectorLabel','Rechazado')+'<rules>'+tag('name','Approved')+tag('conditionLogic','and')+'<conditions>'+tag('leftValueReference','$Record.HR_Outcome__c')+tag('operator','EqualTo')+right('$CustomMetadata.HR_System_Config__mdt.ContractApproved.Config_Value__c')+'</conditions>'+connector('ApplyContract')+tag('label','Aprobado')+'</rules></decisions>'
decision=decision.replace('<defaultConnectorLabel>', '<defaultConnector>'+tag('targetReference','RejectContract')+'</defaultConnector><defaultConnectorLabel>')
compare='<decisions>'+node('SalaryChanged','Cambio salarial')+tag('defaultConnectorLabel','Sin cambio')+'<rules>'+tag('name','NewSalary')+tag('conditionLogic','and')+'<conditions>'+tag('leftValueReference',staff+'HR_Current_Salary__c')+tag('operator','NotEqualTo')+right(salary)+'</conditions>'+connector('History')+tag('label','Cambio')+'</rules></decisions>'
history='<recordCreates>'+node('History','Historial salarial')+connector('ApplyEmployee')+''.join(assignment(field,value) for field,value in [('HR_Employee__c',parent+'HR_Employee__c'),('HR_Previous_Salary__c',staff+'HR_Current_Salary__c'),('HR_New_Salary__c',salary),('HR_Effective_Date__c','$Flow.CurrentDate'),('HR_Reason__c','$CustomMetadata.HR_System_Config__mdt.SalaryReason.Config_Value__c')])+tag('object',api('Salary_History'))+'</recordCreates>'
start='<start>'+tag('locationX',0)+tag('locationY',0)+connector('Decision')+tag('filterLogic','and')+'<filters>'+tag('field','HR_Outcome__c')+tag('operator','IsNull')+'<value><booleanValue>false</booleanValue></value></filters>'+tag('object',api('Contract_Approval'))+tag('recordTriggerType','Update')+tag('triggerType','RecordAfterSave')+tag('doesRequireRecordChangedToMeetCriteria','true')+'</start>'
config('ContractApproved','Aprobado')
for name in ['HR_ContractApprovalService_Test','HR_PolicyService_Test']:apex('tests',name)
config('CloseCron','0 10 * * * ?');config('CloseJob','RH Cierre de asistencia');config('CloseScope','40')
query('CloseStaff',api('Employee'),select(['Branch','Shift','Hire_Date','Termination_Date']),'HR_Status__c = :active',1001)
query('CloseSites',api('Branch'),select(['Timezone','Country']),'Id IN :ids',201)
query('CloseShifts',api('Shift'),select(['Start_Time','End_Time','Work_Days']),'Id IN :ids',201)
query('CloseMarks',api('Attendance_Log'),select(['Key','Status','Four_Required','Check_In','Check_Out','Lunch_In','Lunch_Out','Open_Key']),'HR_Key__c IN :keys',501)
query('CloseJob','CronTrigger','Id,State','CronJobDetailId IN :ids',10)
query('CloseJobDetails','CronJobDetail','Id','Name = :name',10)
apex('oleada2_operacion','HR_AttendanceCloseBatch');permissions('Admin',classes=['HR_AttendanceCloseBatch'])
labels({'HR_ASI_BTN_CLOSE_DAY':'Cerrar jornadas vencidas','HR_ASI_BTN_SCHEDULE':'Activar cierre automático','HR_ASI_MSG_CLOSE':'Proceso de cierre registrado.'})
object_def('Receipt_Dispatch','Envío de recibo','Envíos de recibo','ControlledByParent')
for name,spec in {'Employee':('Empleado destinatario','MasterDetail',(api('Employee'),'ReceiptDispatches')),'Status':('Estado del envío','Picklist',['Pendiente','Enviado','Rechazado']),'Open_Key':('Envío pendiente','Unique'),'Processed':('Fecha de procesamiento','DateTime')}.items():field('Receipt_Dispatch',name,*spec)
config('DeliveryTokens',json.dumps({'pending':'Pendiente','sent':'Enviado','failed':'Rechazado','job':'RH Envíos de nómina','cron':'0 25 * * * ?'},separators=(',',':')))
query('DeliveryEmployee',api('Employee'),select(['Branch','Email','User','Manager']),'Id = :employee',1)
query('DeliveryPayroll',api('Payroll_Receipt'),select(['Employee','Payroll_Period','File_Id'])+',Name,CreatedDate','HR_Employee__c = :employee AND HR_File_Id__c != :empty',1,'CreatedDate DESC,Id DESC')
query('DeliveryLeave',api('Leave_Request'),select(['Employee','Status','Notification_Sent'])+',Name','Id = :requestId',1)
query('DeliveryRequests',api('Receipt_Dispatch'),select(['Employee','Status','Open_Key'])+',CreatedById','HR_Status__c = :pending',1001)
query('DeliveryLocked',api('Receipt_Dispatch'),select(['Employee','Status','Open_Key'])+',CreatedById','Id = :recordId',1)
query('DeliveryActor',api('Employee'),select(['User']),'HR_User__c = :actor',2)
query('DeliveryFile','ContentVersion','Id,FirstPublishLocationId,HR_Payslip_Employee__c,FileType','Id = :version AND HR_Payslip_Employee__c = :employeeKey AND IsLatest = :latest',1)
query('TeamMonth',api('Attendance_Log'),select(['Date','Check_In','Lunch_Out','Lunch_In','Check_Out','Status','Worked_Hours','Lunch_Excess']),'HR_Employee__c = :employee AND HR_Date__c >= :start AND HR_Date__c <= :finish',33,'HR_Date__c DESC')
query('TeamLeaves',api('Leave_Request'),select(['Start_Date','End_Date','Status','Notification_Sent'])+',Name','HR_Employee__c = :employee',101,'CreatedDate DESC')
query('TeamHierarchy',api('Employee'),select(['Manager','User']),'',1001)
query('EmployeeContract',api('Contract'),'Id,Name','HR_Employee__c = :employee',1,'CreatedDate DESC')
for group in ['Branch','Department','Position','Shift']:query('CountStaff'+group,api('Employee'),'Id','HR_'+group+'__c = :id AND HR_Status__c = :active',1001)
query('CountUnits',api('Department'),'Id','HR_Branch__c = :id',1001);query('CountJobs',api('Position'),'Id','HR_Department__c = :id',1001)
query('ApprovalDispatchGrant','PermissionSetAssignment','Id','AssigneeId = :actor AND PermissionSetId IN :ids',5)
config('DeliveryAdminSet','HR_Admin_PS');config('DeliveryLeaderSet','HR_Gerente_PS');config('DeliveryScope','1')

def activate_pages():
    app='applications/HR_People.app-meta.xml';doc=minidom.parseString((BASE/app).read_text(encoding='utf-8'));root=doc.documentElement;changed=False
    for obj,label in [('Branch','Sucursal'),('Department','Departamento'),('Position','Puesto'),('Employee','Empleado'),('Contract','Contrato'),('Shift','Turno')]:
        name='hr'+obj+'RecordView';page='HR_'+obj+'_Record';bundle(name,label,'lightning__RecordPage',obj)
        store(f'lwc/{name}/{name}.js',"import { LightningElement, api } from 'lwc';\nexport default class Hr"+obj+"RecordView extends LightningElement { @api recordId; }\n")
        store(f'lwc/{name}/{name}.html','<template><c-hr-record-workspace record-id={recordId} kind="'+obj+'"></c-hr-record-workspace></template>\n')
        def region(slot,component,identifier):return '<flexiPageRegions><itemInstances><componentInstance>'+tag('componentName',component)+tag('identifier',identifier)+'</componentInstance></itemInstances>'+tag('name',slot)+tag('type','Region')+'</flexiPageRegions>'
        xml(f'flexipages/{page}.flexipage-meta.xml','FlexiPage',region('header','force:highlightsPanel','coreHighlights')+region('main','c:'+name,'coreWorkspace')+region('sidebar','force:relatedListContainer','coreRelated')+tag('masterLabel',label+' RH')+tag('sobjectType',api(obj))+'<template>'+tag('name','flexipage:recordHomeTemplateDesktop')+'</template>'+tag('type','RecordPage'))
        for size in ['Large','Small']:
            existing=[el for el in root.getElementsByTagName('actionOverrides') if all(el.getElementsByTagName(key) and el.getElementsByTagName(key)[0].firstChild.nodeValue==value for key,value in [('pageOrSobjectType',api(obj)),('formFactor',size),('actionName','View')])]
            if existing:
                assert existing[0].getElementsByTagName('content')[0].firstChild.nodeValue==page;continue
            if CHECK:raise ValueError((obj,size))
            value='<actionOverrides>'+tag('actionName','View')+tag('content',page)+tag('formFactor',size)+tag('pageOrSobjectType',api(obj))+tag('type','Flexipage')+'</actionOverrides>';root.insertBefore(doc.importNode(minidom.parseString(value).documentElement,True),root.firstChild);changed=True
    if changed:store(app,HEADER+root.toxml()+'\n')
activate_pages()
for name in ['hrRecordWorkspace','hrContractApprovals']:xml(f'lwc/{name}/{name}.js-meta.xml','LightningComponentBundle',tag('apiVersion','68.0')+tag('isExposed','false'))
query('SalaryTimeline',api('Salary_History'),select(['Effective_Date','Previous_Salary','New_Salary']),'HR_Employee__c = :employee',101,'HR_Effective_Date__c DESC')
for name in ['HR_TeamOperations_Test','HR_ReceiptDeliveryBatch_Test','HR_AttendanceCloseBatch_Test']:apex('tests',name)
for role in ['Admin','Gerente','Empleado','Nomina']:
    permissions(role,'Receipt_Dispatch','rce' if role in ['Admin','Nomina'] else 'rc',reads=['Status','Open_Key','Processed'],writes=['Open_Key','Status','Processed'] if role in ['Admin','Nomina'] else ['Open_Key','Status'],classes=['HR_TeamOperations'])
for role in ['Admin','Nomina']:permissions(role,classes=['HR_ReceiptDeliveryBatch'])
apex('oleada2_operacion','HR_TeamOperations');apex('oleada3_nomina_int','HR_ReceiptDeliveryBatch');handler('Receipt_Dispatch','HR_DispatchTrigger','HR_OperationGuard',['BEFORE_INSERT','BEFORE_UPDATE','BEFORE_DELETE'])
labels({'HR_NOM_MSG_QUEUED':'Envío de recibo pendiente de procesamiento por nómina.','HR_NOM_BTN_SCHEDULE':'Activar envío periódico de recibos','HR_NOM_BTN_PROCESS':'Procesar envíos pendientes','HR_EMP_LBL_TEAM_MEMBER':'Empleado del equipo','HR_ASI_BTN_PUNCH':'Registrar marcaje','HR_ASI_LBL_NET':'Horas netas','HR_ASI_LBL_DAY':'Jornada','HR_EMP_HDR_PROFILE':'Perfil y datos laborales','HR_EMP_HDR_HISTORY':'Vacaciones e historial salarial','HR_EMP_BTN_CONTRACT':'Ver contrato','HR_EMP_HDR_METRICS':'Indicadores','HR_ORG_LBL_ACTIVE_STAFF':'Plantilla activa','HR_ORG_LBL_POSITIONS':'Puestos','HR_ORG_LBL_DEPARTMENTS':'Departamentos','HR_ORG_LBL_HEADCOUNT':'Plazas autorizadas','HR_ORG_LBL_ASSIGNED':'Empleados asignados','HR_ORG_LBL_BAND':'Banda salarial','HR_ORG_LBL_RELATED':'Registros relacionados','HR_ASI_LBL_MONTH':'Mes de asistencia','HR_ORG_LBL_DETAILS':'Detalles'})
xml('flows/HR_ContractDecision.flow-meta.xml','Flow',tag('apiVersion','68.0')+decision+compare+tag('environments','Default')+tag('interviewLabel','Decisión de contrato {!$Flow.CurrentDateTime}')+tag('label','Aplicar decisión de contrato RH')+tag('processType','AutoLaunchedFlow')+history+update('ApplyContract','Confirmar contrato',api('Contract'),'$Record.HR_Contract__c',[('HR_Approval_Status__c','$Record.HR_Outcome__c'),('HR_Base_Salary__c',salary)],'SalaryChanged')+update('ApplyEmployee','Actualizar salario',api('Employee'),parent+'HR_Employee__c',[('HR_Current_Salary__c',salary)])+update('RejectContract','Rechazar contrato',api('Contract'),'$Record.HR_Contract__c',[('HR_Approval_Status__c','$Record.HR_Outcome__c')])+start+tag('status','Active'))