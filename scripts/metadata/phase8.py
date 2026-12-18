"""Build the additive Phase 8 DX catalog. --check is read-only."""
import json
import sys
from pathlib import Path
from xml.dom import minidom
from xml.sax.saxutils import escape

BASE=Path(__file__).resolve().parents[2]/'force-app/main/default'
CHECK='--check' in sys.argv
NS='http://soap.sforce.com/2006/04/metadata'
HEADER='<?xml version="1.0" encoding="UTF-8"?>\n'
def tag(name,value):return '<'+name+'>'+escape(str(value))+'</'+name+'>'
def api(name):return 'HR_'+name+'__c'
def store(path,body):
    dest=BASE/path
    if dest.exists() and dest.read_text(encoding='utf8')==body:return
    if CHECK:raise ValueError(path)
    dest.parent.mkdir(parents=True,exist_ok=True);dest.write_text(body,encoding='utf8',newline='\n')
def xml(path,root,body,attrs=''):store(path,HEADER+f'<{root} xmlns="{NS}"{attrs}>\n'+body+f'\n</{root}>\n')
def obj(name,label,plural,sharing):
    xml(f'objects/{api(name)}/{api(name)}.object-meta.xml','CustomObject',tag('deploymentStatus','Deployed')+tag('enableReports','true')+tag('label',label)+'<nameField>'+tag('label',label)+tag('type','Text')+'</nameField>'+tag('pluralLabel',plural)+tag('sharingModel',sharing))
def field(objname,name,label,kind,arg=None):
    desc={'fullName':api(name),'label':label,'type':kind};extra=''
    if kind=='Text':desc['length']=arg
    if kind=='Unique':desc.update(type='Text',length=arg,unique='true',externalId='true')
    if kind=='LongTextArea':desc.update(length=2000,visibleLines=3)
    if kind in ('Number','Currency'):desc.update(precision=arg[0],scale=arg[1])
    if kind=='Checkbox':desc['defaultValue']='true' if arg else 'false'
    if kind in ('Lookup','MasterDetail'):
        target,rel=arg;desc.update(referenceTo=target if target=='User' else api(target),relationshipLabel=label,relationshipName='HR_'+rel)
        if kind=='Lookup':desc['deleteConstraint']='SetNull' if target=='User' else 'Restrict'
        else:desc['writeRequiresMasterRead']='false'
    if kind=='Picklist':extra='<valueSet><restricted>true</restricted><valueSetDefinition><sorted>false</sorted>'+''.join('<value>'+tag('fullName',item)+tag('default',str(index==0).lower())+tag('label',item.replace('_',' '))+'</value>' for index,item in enumerate(arg.split()))+'</valueSetDefinition></valueSet>'
    xml(f'objects/{api(objname)}/fields/{api(name)}.field-meta.xml','CustomField',''.join(tag(key,desc[key]) for key in ['fullName','defaultValue','deleteConstraint','externalId','label','length','precision','referenceTo','relationshipLabel','relationshipName','scale','type','unique','visibleLines','writeRequiresMasterRead'] if key in desc)+extra)
def cmdt(typ,key,data):
    body=tag('label',key)+tag('protected','false')
    for name,value in data.items():
        datatype='boolean' if isinstance(value,bool) else 'double' if isinstance(value,int) else 'string';value=str(value).lower() if isinstance(value,bool) else str(value);body+='\n<values>'+tag('field',name)+f'<value xsi:type="xsd:{datatype}">'+escape(value)+'</value></values>'
    xml(f'customMetadata/HR_{typ}.{key}.md-meta.xml','CustomMetadata',body,' xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema"')
def cfg(key,value):
    if isinstance(value,dict):value=json.dumps(value,ensure_ascii=False,separators=(',',':'))
    assert len(value)<=255,key
    cmdt('System_Config',key,{'Config_Key__c':key,'Config_Value__c':value,'Module__c':'Operacion','Is_Active__c':True})
def plan(key,objname,cols,where='',limit=201,order=None):
    cols=','.join(item if item in ('Id','Name','CreatedDate','OwnerId','IsLatest','Title','VersionData','FileType','DeveloperName') else api(item) for item in cols.split());assert len(cols)<255,(key,len(cols));data={'Object_API_Name__c':api(objname),'Fields_CSV__c':cols,'Query_Limit__c':limit,'Is_Active__c':True}
    if where:data['Where_Clause__c']=where
    if order:data['Order_By__c']=order
    cmdt('Query_Config',key,data)
def extend(path,kind,identity,value,fragment):
    dest=BASE/path;body=dest.read_text(encoding='utf8');doc=minidom.parseString(body);root=doc.documentElement;nodes=[el for el in root.childNodes if el.nodeType==el.ELEMENT_NODE];found=[]
    for elem in nodes:
        if elem.tagName!=kind:continue
        keys=elem.getElementsByTagName(identity) if identity else [elem]
        if keys and keys[0].firstChild and keys[0].firstChild.nodeValue==value:found.append(elem)
    if found:return
    if CHECK:raise ValueError((path,value))
    before=next((elem for elem in nodes if elem.tagName>kind),None);root.insertBefore(doc.importNode(minidom.parseString(fragment).documentElement,True),before);root.insertBefore(doc.createTextNode('\n    '),before);store(path,body[:body.index('<'+root.tagName)]+root.toxml()+'\n')
def labels(items):
    for key,value in items.items():extend('labels/CustomLabels.labels-meta.xml','labels','fullName',key,'<labels>'+tag('fullName',key)+tag('language','es')+tag('protected','false')+tag('shortDescription',key)+tag('value',value)+'</labels>')
def perm(role,objname=None,access='',reads='',writes='',classes=(),tabs=()):
    path=f'permissionsets/HR_{role}_PS.permissionset-meta.xml'
    for name in sorted(set(reads.split()+writes.split())):
        value=api(objname)+'.'+api(name);extend(path,'fieldPermissions','field',value,'<fieldPermissions>'+tag('editable',str(name in writes.split()).lower())+tag('field',value)+tag('readable','true')+'</fieldPermissions>')
    if access:extend(path,'objectPermissions','object',api(objname),'<objectPermissions>'+''.join(tag(k,str(v in access).lower()) for k,v in [('allowCreate','c'),('allowDelete','d'),('allowEdit','e'),('allowRead','r')])+tag('modifyAllRecords','false')+tag('object',api(objname))+tag('viewAllRecords','false')+'</objectPermissions>')
    for cls in classes:extend(path,'classAccesses','apexClass',cls,'<classAccesses>'+tag('apexClass',cls)+tag('enabled','true')+'</classAccesses>')
    for tab in tabs:extend(path,'tabSettings','tab',tab,'<tabSettings>'+tag('tab',tab)+tag('visibility','Visible')+'</tabSettings>')
def apex(folder,name):xml(f'classes/{folder}/{name}.cls-meta.xml','ApexClass',tag('apiVersion','68.0')+tag('status','Active'))
def trigger(name,objname,handler,events):
    store(f'triggers/{name}.trigger',f'trigger {name} on {api(objname)} ('+', '.join(event.lower().replace('_',' ') for event in events)+') {\n    HR_TriggerDispatcher.run('+api(objname)+'.SObjectType);\n}\n');xml(f'triggers/{name}.trigger-meta.xml','ApexTrigger',tag('apiVersion','68.0')+tag('status','Active'))
    for event in events:cmdt('Runtime_Handler',name+event.title().replace('_',''),{'Event_Key__c':api(objname)+'.'+event,'Apex_Class_Name__c':handler,'Execution_Order__c':10,'Is_Active__c':True})
def bundle(name,label=None):xml(f'lwc/{name}/{name}.js-meta.xml','LightningComponentBundle',tag('apiVersion','68.0')+tag('isExposed',str(bool(label)).lower())+(tag('masterLabel',label)+'<targets>'+tag('target','lightning__Tab')+'</targets>' if label else ''))

obj('Lifecycle_Task','Tarea de ciclo laboral','Tareas de ciclo laboral','ControlledByParent');obj('Asset_Assignment','Resguardo','Resguardos','ControlledByParent')
for name,label,kind,arg in [('Employee','Empleado','MasterDetail',('Employee','LifecycleTasks')),('Phase','Fase','Picklist','Onboarding Offboarding'),('Area','Área','Picklist','TI RH Gerente Finanzas'),('Assigned_User','Responsable','Lookup',('User','LifecycleAssigned')),('Due_Date','Vencimiento','Date',None),('Status','Estado','Picklist','Pendiente En_Progreso Completada'),('Notes','Notas','LongTextArea',None),('Key','Clave de tarea','Unique',100)]:field('Lifecycle_Task',name,label,kind,arg)
for name,label,kind,arg in [('Employee','Empleado','MasterDetail',('Employee','Assets')),('Category','Categoría','Picklist','Computo Telefonia Vehiculo Acceso Uniforme Otro'),('Serial_Number','Número de serie','Text',100),('Assigned_Date','Fecha de asignación','Date',None),('Return_Date','Fecha de resolución','Date',None),('Status','Estado','Picklist','Asignado Devuelto Danado_Extraviado')]:field('Asset_Assignment',name,label,kind,arg)
cfg('LifecycleRules',{'in':'Onboarding','out':'Offboarding','it':'TI','hr':'RH','lead':'Gerente','pending':'Pendiente','asset':'Asignado','terminated':'Baja','dueDays':3})
plan('F8LifeTasks','Lifecycle_Task','Id Name Employee Phase Area Assigned_User Status Due_Date','HR_Employee__c IN :ids AND HR_Phase__c = :phase',1001)
plan('F8AssetsAssigned','Asset_Assignment','Id Employee','HR_Employee__c IN :ids AND HR_Status__c = :status',5001)
plan('F8Assets','Asset_Assignment','Id Name Category Serial_Number Assigned_Date Return_Date Status','HR_Employee__c = :employee',201,'HR_Assigned_Date__c DESC')
plan('F8AssetStaff','Employee','Id Status Manager User','Id IN :ids',201)
for role in ['Admin','Gerente','Empleado']:
    perm(role,'Lifecycle_Task','rce' if role=='Admin' else 'r','Phase Area Assigned_User Due_Date Status Notes Key','Phase Area Assigned_User Due_Date Status Notes Key' if role=='Admin' else '')
    perm(role,'Asset_Assignment','rce' if role=='Admin' else 'r','Category Serial_Number Assigned_Date Return_Date Status','Category Serial_Number Assigned_Date Return_Date Status' if role=='Admin' else '',classes=['HR_OffboardingService'])
labels({'HR_ONB_HDR_LIFECYCLE':'Activos y ciclo laboral','HR_ONB_BTN_ASSET':'Asignar activo','HR_ONB_BTN_EXIT':'Iniciar proceso de baja','HR_ONB_ERR_ASSET':'Resuelva los activos asignados antes de confirmar la baja.','HR_ONB_ERR_LIFE':'No fue posible registrar el cambio de ciclo laboral.','HR_ONB_LBL_EXIT_IT':'Revocar accesos y recuperar equipos','HR_ONB_LBL_EXIT_HR':'Entrevista de salida y finiquito','HR_ONB_LBL_EXIT_LEAD':'Entrega de pendientes','HR_ONB_HDR_TASKS':'Tareas de ciclo laboral','HR_ONB_HDR_ASSETS':'Resguardos','HR_ONB_MSG_EXIT':'Proceso de baja preparado.'})
apex('oleada4_talento','HR_OffboardingService');trigger('HR_AssetTrigger','Asset_Assignment','HR_OffboardingService',['BEFORE_INSERT','BEFORE_UPDATE','BEFORE_DELETE'])
plan('F8CourseMembers','Course_Enrollment','Id Employee Training_Course Completion_Date Status Score','HR_Training_Course__c = :courseId',501,'CreatedDate DESC')
plan('F8Grade','Course_Enrollment','Id Employee Status Training_Course','Id = :entry AND HR_Training_Course__c = :courseId',1)
plan('F8CoursePeople','Employee','Id First_Name Last_Name','Id IN :ids',501)
labels({'HR_CAP_HDR_SUITE':'Formación y Cursos','HR_CAP_HDR_PUBLIC':'Catálogo e inscripciones','HR_CAP_HDR_ADMIN':'Administrar cursos','HR_CAP_HDR_ROSTER':'Inscritos y calificaciones','HR_CAP_BTN_ROSTER':'Gestionar inscritos','HR_CAP_BTN_GRADE':'Guardar calificación','HR_CAP_LBL_RUNNING':'En impartición','HR_CAP_LBL_CAPACITY':'Cupo disponible','HR_ONB_BTN_ASSET_STATE':'Actualizar resguardo','HR_ONB_BTN_TASK_STATE':'Actualizar tarea'})
bundle('hrLifecyclePanel');
obj('Holiday','Festivo','Calendario de festivos','Read');obj('Paid_Work','Jornada liquidada','Jornadas liquidadas','ControlledByParent')
for name,label,kind,arg in [('Date','Fecha','Date',None),('Country_Code','País','Text',5),('Branch','Sucursal','Lookup',('Branch','Holidays')),('Is_Active','Activo','Checkbox',True)]:field('Holiday',name,label,kind,arg)
for name,label,kind,arg in [('Employee','Empleado','MasterDetail',('Employee','SettledWork')),('Key','Jornada única','Unique',80)]:field('Paid_Work',name,label,kind,arg)
for name,label,kind,arg in [('Overtime_Hours','Horas extra','Number',(5,2)),('Overtime_Status','Decisión sobre horas extra','Picklist','Sin_Extra Pendiente Aprobada Rechazada'),('Justification_Notes','Motivo de justificación o decisión','LongTextArea',None)]:field('Attendance_Log',name,label,kind,arg)
cfg('IncidenceRules',{'none':'Sin_Extra','pending':'Pendiente','yes':'Aprobada','no':'Rechazada','weekly':7,'half':15,'extraCode':'EXT_APR','factor':2,'fixed':'Monto_Fijo','percent':'Porcentaje_Salario'})
plan('F8HolidayRange','Holiday','Id Name Date Country_Code Branch','HR_Is_Active__c = :active AND HR_Date__c >= :first AND HR_Date__c <= :last AND HR_Country_Code__c IN :countries',1001)
plan('F8HolidayAdmin','Holiday','Id Name Date Country_Code Branch Is_Active','HR_Country_Code__c = :country',501,'HR_Date__c DESC')
plan('F8MatrixStaff','Employee','Id Name First_Name Last_Name Manager Department Branch','HR_Status__c = :active',1001,'Name ASC')
plan('F8MatrixMarks','Attendance_Log','Id Employee Date Status Overtime_Hours Overtime_Status Justification_Notes','HR_Employee__c IN :ids AND HR_Date__c >= :first AND HR_Date__c <= :last',5001)
plan('F8MarkDecision','Attendance_Log','Id Employee Date Status Overtime_Hours Overtime_Status Check_Out','Id = :entry',1)
plan('F8Settled','Paid_Work','Id','HR_Key__c = :key',1)
for role in ['Admin','Empleado','Gerente','Nomina','Kiosk']:
    if role!='Kiosk':perm(role,'Holiday','rce' if role=='Admin' else 'r','Date Country_Code Branch Is_Active','Date Country_Code Branch Is_Active' if role=='Admin' else '')
    perm(role,'Attendance_Log',reads='Overtime_Hours Overtime_Status'+(' Justification_Notes' if role in ['Admin','Gerente'] else ''),writes='Overtime_Hours Overtime_Status' if role in ['Empleado','Kiosk'] else 'Overtime_Hours Overtime_Status Justification_Notes' if role in ['Admin','Gerente'] else '')
for role in ['Admin','Nomina','Gerente']:perm(role,'Paid_Work','rc' if role in ['Admin','Nomina'] else 'r','Key','Key' if role in ['Admin','Nomina'] else '')
labels({'HR_ASI_HDR_MATRIX':'Matriz de incidencias','HR_ASI_LBL_WEEK':'Semanal','HR_ASI_LBL_HALF':'Quincenal','HR_ASI_BTN_JUSTIFY':'Justificar incidencia','HR_ASI_BTN_EXTRA_YES':'Aprobar horas extra','HR_ASI_BTN_EXTRA_NO':'Rechazar horas extra','HR_ASI_ERR_DECIDE':'No se puede modificar esta jornada. Revise el alcance, el motivo, la decisión y su liquidación.','HR_ASI_LBL_REASON':'Motivo obligatorio','HR_ASI_HDR_HOLIDAYS':'Días festivos','HR_ASI_BTN_HOLIDAY':'Nuevo festivo','HR_ASI_LBL_EXTRA':'Horas extra','HR_NOM_LBL_OVERTIME':'Horas extra aprobadas'})
for name in ['HR_CommercialAttendance','HR_DailyAttendanceCloseBatch']:apex('oleada2_operacion',name)
bundle('hrAttendanceMatrix','Matriz de incidencias');xml('tabs/HR_Attendance_Matrix.tab-meta.xml','CustomTab',tag('label','Matriz de incidencias')+tag('lwcComponent','hrAttendanceMatrix')+tag('motif','Custom14: Hands'))
extend('applications/HR_People.app-meta.xml','tabs',None,'HR_Attendance_Matrix',tag('tabs','HR_Attendance_Matrix'))
for role in ['Admin','Gerente']:perm(role,classes=['HR_CommercialAttendance'],tabs=['HR_Attendance_Matrix'])
obj('Recurring_Deduction','Crédito o descuento','Créditos y descuentos','ControlledByParent')
credit=[('Employee','Empleado','MasterDetail',('Employee','Credits')),('Type','Concepto','Picklist','INFONAVIT FONACOT Prestamo_Interno Anticipo Fondo_Ahorro Otro'),('Calc_Mode','Cálculo','Picklist','Monto_Fijo Porcentaje_Salario'),('Value','Cuota o porcentaje','Number',(12,2)),('Start_Date','Inicio de vigencia','Date',None),('End_Date','Fin de vigencia','Date',None),('Remaining_Balance','Saldo pendiente','Currency',(14,2)),('Is_Active','Activo','Checkbox',True)]
for name,label,kind,arg in credit:field('Recurring_Deduction',name,label,kind,arg)
for name,label,kind,arg in [('Company_Legal_Name','Razón social','Text',160),('Company_Tax_ID','RFC de la empresa','Text',25),('Employer_Registration','Registro patronal IMSS','Text',60),('Company_Address','Domicilio fiscal','Text',255),('Expiry_Days','Avisos de vencimiento (días)','Text',80),('Overtime_Factor','Factor de pago de horas extra','Number',(5,2))]:field('Policy_Config',name,label,kind,arg)
field('Leave_Request','Medical_Folio','Folio médico IMSS','Text',80)
cfg('CommercialDefaults',{'expiry':'30,15,5','maxDays':366,'extraFactor':2,'medical':'Incapacidad','creditCode':'CRED','job':'RH Vencimientos','cron':'0 5 7 * * ?'})
plan('F8Brand','Policy_Config','Id Key Company_Legal_Name Company_Tax_ID Employer_Registration Company_Address','HR_Key__c IN :keys',201);plan('F8Terms','Policy_Config','Id Key Expiry_Days Overtime_Factor','HR_Key__c IN :keys',201)
plan('F8Credits','Recurring_Deduction','Id Employee Type Calc_Mode Value Start_Date End_Date Remaining_Balance Is_Active','HR_Employee__c IN :ids AND HR_Is_Active__c = :active AND HR_Start_Date__c <= :endDate',1001)
plan('F8PayrollMarks','Attendance_Log','Id Employee Date Check_Out Status Overtime_Hours Overtime_Status','HR_Employee__c IN :ids AND HR_Date__c >= :startDate AND HR_Date__c <= :endDate',5001)
for role in ['Admin','Nomina','Gerente','Empleado']:
    brand='Company_Legal_Name Company_Tax_ID Employer_Registration Company_Address';perm(role,'Policy_Config',reads=brand+(' Expiry_Days Overtime_Factor' if role in ['Admin','Nomina'] else ''),writes=brand+' Expiry_Days Overtime_Factor' if role=='Admin' else '')
    if role!='Nomina':perm(role,'Leave_Request',reads='Medical_Folio',writes='Medical_Folio')
for role in ['Admin','Nomina']:perm(role,'Recurring_Deduction','rce','Type Calc_Mode Value Start_Date End_Date Remaining_Balance Is_Active','Type Calc_Mode Value Start_Date End_Date Remaining_Balance Is_Active')
apex('oleada3_nomina_int','HR_CommercialPayroll');labels({'HR_NOM_ERR_CREDIT':'Revise la vigencia, la cuota y el saldo del crédito.','HR_NOM_LBL_CREDIT':'Descuento recurrente','HR_NOM_LBL_RFC':'RFC','HR_NOM_LBL_IMSS':'Registro patronal IMSS','HR_NOM_LBL_ADDRESS':'Domicilio fiscal','HR_VAC_LBL_PROOF':'Justificante (PDF, JPG o PNG)','HR_ASI_LBL_CALENDAR_DAYS':'Días naturales del rango','HR_NOM_HDR_CREDITS':'Créditos y descuentos'})
def validation(objname,name,formula,error):xml(f'objects/{api(objname)}/validationRules/{name}.validationRule-meta.xml','ValidationRule',tag('fullName',name)+tag('active','true')+tag('errorConditionFormula',formula)+tag('errorMessage',error))
validation('Recurring_Deduction','HR_Valid_Terms','OR(ISBLANK(HR_Start_Date__c), ISBLANK(HR_Value__c), HR_Value__c <= 0, HR_Remaining_Balance__c < 0, AND(NOT(ISBLANK(HR_End_Date__c)),HR_End_Date__c < HR_Start_Date__c), AND(ISPICKVAL(HR_Calc_Mode__c,"Porcentaje_Salario"), HR_Value__c > 100))','La cuota, el porcentaje, la vigencia o el saldo no son válidos.')
def projection(key,name):
    path=f'customMetadata/HR_Query_Config.{key}.md-meta.xml';body=(BASE/path).read_text(encoding='utf8');doc=minidom.parseString(body)
    for pair in doc.getElementsByTagName('values'):
        if pair.getElementsByTagName('field')[0].firstChild.nodeValue=='Fields_CSV__c':
            old=pair.getElementsByTagName('value')[0].firstChild.nodeValue
            if name not in old.split(','):store(path,body.replace('>'+old+'<','>'+old+','+name+'<'))
            return
projection('PayrollStaff',api('Shift'))
obj('Kiosk_Device','Dispositivo kiosko','Dispositivos kiosko','Private')
field('Kiosk_Device','Share_Level','Nivel interno de distribución','Number',(1,0));perm('Admin','Kiosk_Device',writes='Share_Level')
for name,label,kind,arg in [('Branch','Sucursal fija','Lookup',('Branch','KioskDevices')),('Token_Hash','Referencia de activación','Unique',128),('Is_Active','Activo','Checkbox',True),('Last_Seen','Último uso','DateTime',None),('Failures','Denegaciones recientes','Number',(5,0)),('Locked_Until','Bloqueo temporal','DateTime',None)]:field('Kiosk_Device',name,label,kind,arg)
plan('F8Devices','Kiosk_Device','Id Name Branch Is_Active Last_Seen','',501,'Name ASC');plan('F8DeviceAdmin','Kiosk_Device','Id Name Branch Is_Active','Id = :entry',1)
plan('F8TokenDevice','Kiosk_Device','Id Branch Is_Active Failures Locked_Until','HR_Token_Hash__c = :digest',1)
cfg('TabletTransport',{'endpoint':'callout:HR_Kiosk_Transport/services/apexrest/hr/v1/device','timeout':10000,'time':'HH:mm','maxBody':1024});cfg('TabletTokenBytes','32')
labels({'HR_ASI_HDR_DEVICES':'Dispositivos kiosko','HR_ASI_BTN_DEVICE':'Registrar tablet','HR_ASI_BTN_REVOKE':'Revocar dispositivo','HR_ASI_BTN_ENABLE':'Activar dispositivo','HR_ASI_BTN_PAIR':'Vincular tablet','HR_ASI_LBL_TOKEN':'Token de activación','HR_ASI_LBL_TABLET':'Nombre de la tablet','HR_ASI_MSG_PAIRED':'Tablet vinculada a su sucursal.','HR_ASI_MSG_ONCE':'Copie el token ahora. No volverá a mostrarse.','HR_ASI_BTN_COPY':'Copiar token','HR_ASI_BTN_FORGET':'Desvincular tablet','HR_ASI_ERR_DEVICE':'No se pudo validar la tablet o el marcaje. Consulte al operador.','HR_ASI_LBL_LAST_SEEN':'Último uso'})
xml('customPermissions/HR_Tablet_Execute.customPermission-meta.xml','CustomPermission',tag('isLicensed','false')+tag('label','Ejecutar transporte de tablet RH'))
xml('permissionsets/HR_Tablet_Principal_PS.permissionset-meta.xml','PermissionSet','<classAccesses>'+tag('apexClass','HR_TabletGateway')+tag('enabled','true')+'</classAccesses><customPermissions>'+tag('enabled','true')+tag('name','HR_Tablet_Execute')+'</customPermissions>'+''.join('<fieldPermissions>'+tag('editable',str(name in ['Last_Seen','Failures','Locked_Until']).lower())+tag('field',api('Kiosk_Device')+'.'+api(name))+tag('readable','true')+'</fieldPermissions>' for name in ['Branch','Token_Hash','Is_Active','Last_Seen','Failures','Locked_Until'])+tag('hasActivationRequired','false')+tag('label','Principal técnico de tablets RH')+'<objectPermissions><allowCreate>false</allowCreate><allowDelete>false</allowDelete><allowEdit>true</allowEdit><allowRead>true</allowRead><modifyAllRecords>false</modifyAllRecords>'+tag('object',api('Kiosk_Device'))+'<viewAllRecords>false</viewAllRecords></objectPermissions>')
perm('Admin','Kiosk_Device','rce','Branch Is_Active Last_Seen','Branch Token_Hash Is_Active',classes=['HR_KioskDevices']);trigger('HR_DeviceTrigger','Kiosk_Device','HR_OperationGuard',['BEFORE_INSERT','BEFORE_UPDATE','BEFORE_DELETE']);
for name in ['HR_PublicKioskService','HR_TabletGateway','HR_KioskDevices']:apex('oleada2_operacion',name)
xml('externalCredentials/HR_Tablet_Transport.externalCredential-meta.xml','ExternalCredential',tag('authenticationProtocol','Custom')+'<externalCredentialParameters>'+tag('parameterGroup','TabletTransport')+tag('parameterName','TabletTransport')+tag('parameterType','NamedPrincipal')+tag('sequenceNumber',1)+'</externalCredentialParameters>'+tag('label','Transporte de kiosko a configurar'))
xml('namedCredentials/HR_Kiosk_Transport.namedCredential-meta.xml','NamedCredential',tag('allowMergeFieldsInBody','false')+tag('allowMergeFieldsInHeader','false')+tag('calloutStatus','Disabled')+tag('generateAuthorizationHeader','false')+tag('label','Kiosko RH: destino desactivado')+'<namedCredentialParameters>'+tag('parameterName','Url')+tag('parameterType','Url')+tag('parameterValue','https://tablet.invalid')+'</namedCredentialParameters><namedCredentialParameters>'+tag('externalCredential','HR_Tablet_Transport')+tag('parameterName','ExternalCredential')+tag('parameterType','Authentication')+'</namedCredentialParameters>'+tag('namedCredentialType','SecuredEndpoint'))
bundle('hrDeviceAdmin')
cmdt('Query_Config','F8ProofCheck',{'Object_API_Name__c':'ContentVersion','Fields_CSV__c':'Id,SharingPrivacy','Where_Clause__c':'FirstPublishLocationId = :entry','Query_Limit__c':2,'Is_Active__c':True})
plan('F8EmployeeCredits','Recurring_Deduction','Id Name Type Calc_Mode Value Start_Date End_Date Remaining_Balance Is_Active','HR_Employee__c = :employee',201,'HR_Start_Date__c DESC');bundle('hrEmployeeCredits');labels({'HR_NOM_BTN_CREDIT':'Registrar crédito o descuento','HR_NOM_LBL_REMAINING':'Saldo pendiente'})
for role in ['Admin','Nomina']:perm(role,classes=['HR_CommercialPayroll'])
published=minidom.parse(str(BASE/'customMetadata/HR_Query_Config.EnterpriseCourses.md-meta.xml'));values={}
for pair in published.getElementsByTagName('values'):
    fld=pair.getElementsByTagName('field')[0].firstChild.nodeValue;val=pair.getElementsByTagName('value')[0].firstChild.nodeValue;values[fld]=int(val) if fld=='Query_Limit__c' else True if fld=='Is_Active__c' else val
values['Where_Clause__c']='HR_Status__c IN :stages';cmdt('Query_Config','F8PublishedCourses',values)
xml('groups/HR_Tablet_Operators.group-meta.xml','Group',tag('doesIncludeBosses','false')+tag('name','Operadores técnicos de tablets RH'))
xml('sharingRules/HR_Kiosk_Device__c.sharingRules-meta.xml','SharingRules','<sharingCriteriaRules>'+tag('fullName','HR_Active_Device_Operators')+tag('accessLevel','Edit')+tag('label','Tablets activas al grupo de transporte')+'<sharedTo>'+tag('group','HR_Tablet_Operators')+'</sharedTo><criteriaItems>'+tag('field',api('Share_Level'))+tag('operation','equals')+tag('value','1')+'</criteriaItems></sharingCriteriaRules>')
validation('Holiday','HR_HolidayScope','OR(ISBLANK(HR_Date__c), NOT(REGEX(HR_Country_Code__c,"[A-Z]{2,5}")), AND(NOT(ISBLANK(HR_Branch__c)),HR_Country_Code__c <> BLANKVALUE(HR_Branch__r.HR_Country__c,$CustomMetadata.HR_System_Config__mdt.AnnualCountry.Config_Value__c)))','Seleccione fecha y país válidos; el país debe coincidir con la sucursal.')
for name in ['HR_PublicKioskService_Test','HR_TabletGateway_Test','HR_KioskDevices_Test','HR_CommercialAttendance_Test','HR_CommercialPayroll_Test','HR_ContractExpiryBatch_Test','HR_DailyAttendanceCloseBatch_Test']:apex('tests',name)
obj('Contract_Alert','Aviso de contrato','Avisos de contrato','ControlledByParent');field('Contract_Alert','Contract','Contrato','MasterDetail',('Contract','ExpiryAlerts'));field('Contract_Alert','Key','Clave diaria','Unique',80)
plan('F8ExpiryCandidates','Contract','Id','HR_Status__c IN :stages AND HR_End_Date__c >= :first AND HR_End_Date__c <= :last',1001)
plan('F8ExpiryContract','Contract','Id Name Employee End_Date Status','Id = :entry',1)
plan('F8ExpiryLog','Contract_Alert','Id','HR_Key__c = :key',1)
plan('F8ExpiryStaff','Employee','Id Branch Manager User','Id IN :ids',201)
labels({'HR_EMP_HDR_EXPIRY':'Vencimientos de contratos','HR_EMP_MSG_EXPIRY':'Un contrato laboral requiere revisión por próxima fecha de vencimiento.','HR_EMP_BTN_EXPIRY':'Revisar vencimientos','HR_EMP_BTN_SCHEDULE_EXPIRY':'Programar revisión diaria','HR_EMP_ERR_EXPIRY':'Revise los días de aviso y los responsables de RH y del empleado.'})
apex('oleada1_core_hr','HR_ContractExpiryBatch');perm('Admin','Contract_Alert','rc','Key','Key',classes=['HR_ContractExpiryBatch']);trigger('HR_AlertTrigger','Contract_Alert','HR_OperationGuard',['BEFORE_INSERT','BEFORE_UPDATE','BEFORE_DELETE']);cfg('ExpiryNotice','HR_Contract_Expiry');cfg('ExpiryScope','1');xml('notificationtypes/HR_Contract_Expiry.notiftype-meta.xml','CustomNotificationType',tag('customNotifTypeName','HR_Contract_Expiry')+tag('desktop','true')+tag('masterLabel','Vencimiento de contrato RH')+tag('mobile','true'))