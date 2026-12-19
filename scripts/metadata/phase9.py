"""Generate Phase 9 DX metadata, or compare it without writing with --check."""
import argparse
import json
from pathlib import Path
from xml.dom import minidom
from xml.sax.saxutils import escape

BASE = Path(__file__).resolve().parents[2] / 'force-app/main/default'
NS = 'http://soap.sforce.com/2006/04/metadata'
HEADER = '<?xml version="1.0" encoding="UTF-8"?>\n'
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--check', action='store_true')
CHECK = parser.parse_args().check


def store(path, body):
    dest = BASE / path
    if dest.exists() and dest.read_text(encoding='utf-8') == body:
        return
    if CHECK:
        raise SystemExit(f'Metadata distinta: {path}')
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(body, encoding='utf-8', newline='\n')


def tag(name, text):
    return f'<{name}>{escape(str(text))}</{name}>'


def xml(path, root, body, attrs=''):
    store(path, HEADER + f'<{root} xmlns="{NS}"{attrs}>\n{body}\n</{root}>\n')


def cmdt(kind, key, values):
    parts = [tag('label', key), tag('protected', 'false')]
    for field, value in values.items():
        datatype = 'boolean' if isinstance(value, bool) else 'double' if isinstance(value, int) else 'string'
        text = str(value).lower() if isinstance(value, bool) else str(value)
        parts.append('    <values>' + tag('field', field) + f'<value xsi:type="xsd:{datatype}">{escape(text)}</value></values>')
    xml(f'customMetadata/HR_{kind}.{key}.md-meta.xml', 'CustomMetadata', '\n'.join(parts), ' xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema"')


def plan(key, obj, fields, where, limit, order=None, optional=None):
    assert 0 < len(fields) < 255 and len(where) < 255 and limit > 0
    data = {'Object_API_Name__c': obj, 'Fields_CSV__c': fields, 'Query_Limit__c': limit, 'Is_Active__c': True}
    if where:
        data['Where_Clause__c'] = where
    if order:
        data['Order_By__c'] = order
    if optional:
        data['Optional_Filters__c'] = optional
    cmdt('Query_Config', 'CC' + key, data)


def config(key, value):
    assert len(value) <= 255
    cmdt('System_Config', 'CC' + key, {'Config_Key__c': 'CC' + key, 'Config_Value__c': value, 'Module__c': 'Operacion', 'Is_Active__c': True})


def merge(path, kind, key, fragments):
    old = (BASE / path).read_text(encoding='utf-8')
    doc = minidom.parseString(old)
    root = doc.documentElement
    changed = False
    for name, fragment in fragments.items():
        nodes = [el for el in root.childNodes if el.nodeType == el.ELEMENT_NODE]
        matches = [el for el in nodes if el.tagName == kind and el.getElementsByTagName(key)[0].firstChild.nodeValue == name]
        assert len(matches) <= 1, (path, name)
        new = doc.importNode(minidom.parseString(fragment).documentElement, True)
        if matches and matches[0].toxml() == new.toxml():
            continue
        if matches:
            root.replaceChild(new, matches[0])
        else:
            before = next((el for el in nodes if el.tagName > kind), None)
            root.insertBefore(new, before)
            root.insertBefore(doc.createTextNode('\n    '), before)
        changed = True
    if changed:
        store(path, old[:old.index('<' + root.tagName)] + root.toxml() + '\n')


plan('ActiveSite', 'HR_Branch__c', 'Id', 'HR_Is_Active__c = :active', 1)
plan('AnyShift', 'HR_Shift__c', 'Id', '', 1)
plan('ActiveDevice', 'HR_Kiosk_Device__c', 'Id', 'HR_Is_Active__c = :active', 1)
plan('JobDetails', 'CronJobDetail', 'Id,Name,JobType', 'Name IN :names AND JobType = :kind', 101)
plan('Schedules', 'CronTrigger', 'Id,CronJobDetailId,State,CronExpression,NextFireTime,TimeZoneSidKey', 'CronJobDetailId IN :ids AND State IN :states', 101)
plan('Guests', 'User', 'Id,ProfileId', 'UserType = :kind AND IsActive = :active', 201)
plan('Class', 'ApexClass', 'Id', 'Name = :name AND NamespacePrefix = :ns', 1)
plan('ClassGrants', 'SetupEntityAccess', 'ParentId', 'SetupEntityId = :classId', 501)
plan('GuestProfiles', 'PermissionSet', 'Id', 'ProfileId IN :profiles AND Id IN :parents', 1)
plan('EffectiveGrant', 'PermissionSetAssignment', 'Id', 'AssigneeId IN :users AND PermissionSetId IN :sets AND IsActive = :active', 1)
plan('ManagedSets', 'PermissionSet', 'Id,Name,Label', 'Name IN :names AND IsOwnedByProfile = :owned AND NamespacePrefix = :ns', 7)
plan('Users', 'User', 'Id,Name,Email,UserType', 'IsActive = :active AND UserType IN :kinds', 26, 'Id ASC', 'Name LIKE :needle|Email LIKE :needle;Id > :cursor')
plan('TargetUser', 'User', 'Id,UserType', 'Id = :target AND IsActive = :active', 1)
plan('Assignments', 'PermissionSetAssignment', 'Id,AssigneeId,PermissionSetId,IsActive', 'AssigneeId IN :users AND PermissionSetId IN :sets AND PermissionSetGroupId = :empty', 201)
plan('Sites', 'HR_Branch__c', 'Id,Name,HR_Code__c,HR_Is_Active__c,HR_Geo_Location__Latitude__s,HR_Geo_Location__Longitude__s,HR_Geofence_Radius_Meters__c', '', 26, 'Id ASC', 'Id > :cursor')
plan('Shifts', 'HR_Shift__c', 'Id,Name,HR_Start_Time__c,HR_End_Time__c,HR_Tolerance_Minutes__c,HR_Work_Days__c', '', 26, 'Id ASC', 'Id > :cursor')
config('Roles', json.dumps({'admin':'HR_Admin_PS','payroll':'HR_Nomina_PS','leader':'HR_Gerente_PS','employee':'HR_Empleado_PS','kiosk':'HR_Kiosk_PS','guest':'HR_Kiosk_Guest_PS'}, separators=(',', ':')))
config('Platform', json.dumps({'internal':'Standard','guest':'Guest','class':'HR_PublicKioskService','apexJob':'7','live':'WAITING,ACQUIRED,EXECUTING,BLOCKED','paused':'PAUSED,PAUSED_BLOCKED','days':'1,2,3,4,5,6,7'}, separators=(',', ':')))
texts = {
    'HR_ORG_HDR_STARTUP':'Arranque y automatizaciones','HR_ORG_HDR_ROLES':'Usuarios y roles RH','HR_ORG_HDR_CATALOGS':'Sucursales y turnos',
    'HR_ORG_HDR_HEALTH':'Salud del sistema','HR_ORG_BTN_INITIALIZE':'Inicializar espacio de trabajo','HR_ORG_MSG_READY':'Espacio de trabajo inicializado.',
    'HR_ORG_LBL_HEALTH_POLICY':'Política empresarial','HR_ORG_LBL_HEALTH_SITE':'Sucursal activa','HR_ORG_LBL_HEALTH_SHIFT':'Turno laboral','HR_ORG_LBL_HEALTH_JOBS':'Procesos programados','HR_ORG_LBL_HEALTH_DEVICE':'Tablet activa','HR_ORG_LBL_HEALTH_GUEST':'Acceso del invitado al kiosko',
    'HR_ORG_LBL_OK':'Listo','HR_ORG_LBL_WARNING':'Requiere revisión','HR_ORG_LBL_PENDING':'Pendiente','HR_ORG_LBL_PAUSED':'Pausado','HR_ORG_LBL_ENABLED':'Activo',
    'HR_ORG_HDR_GUEST_GUIDE':'Activación de Experience Cloud','HR_ORG_MSG_GUEST_ONE':'En Experience Builder, coloque Kiosko checador en la página HTTPS y publique según el procedimiento de su empresa.',
    'HR_ORG_MSG_GUEST_TWO':'En Usuarios y roles RH, seleccione el invitado de ese sitio y habilite únicamente Acceso al kiosko público. Si Salesforce impide asignar el permiso, el administrador del sitio debe habilitar la clase HR_PublicKioskService en el perfil invitado.',
    'HR_ORG_MSG_GUEST_THREE':'Registre el dispositivo y su sucursal en Configuración RH. Vincule la tablet con el token de un solo uso visual y pruebe ubicación, marcaje y revocación.',
    'HR_ORG_LBL_CLOSE_JOB':'Cierre nocturno de asistencia','HR_ORG_LBL_EXPIRY_JOB':'Alertas de vencimiento de contratos','HR_ORG_LBL_CRON':'Expresión configurada','HR_ORG_LBL_EFFECTIVE_CRON':'Expresión vigente','HR_ORG_LBL_NEXT':'Próxima ejecución','HR_ORG_BTN_ENABLE':'Activar','HR_ORG_BTN_PAUSE':'Pausar','HR_ORG_LBL_TIMEZONE':'Zona horaria',
    'HR_ORG_ERR_CENTER':'No tiene autorización o acceso suficiente para esta operación de RH.','HR_ORG_ERR_JOB':'No se pudo identificar una programación única y segura. Revise los horarios de RH.','HR_ORG_ERR_ROLE':'No se pudo cambiar el rol. Compruebe los permisos de asignación y el usuario activo.',
    'HR_ORG_ERR_LICENSE':'La licencia del usuario no admite este permiso o no quedan licencias disponibles. No se modificó el rol.','HR_ORG_ERR_SELF_ROLE':'No puede retirar su propio permiso de Administración RH.','HR_ORG_MSG_ROLE':'Rol actualizado; auditoría encolada.','HR_ORG_MSG_UNCHANGED':'Sin cambios.',
    'HR_ORG_LBL_INTERNAL_USERS':'Usuarios internos','HR_ORG_LBL_GUEST_USERS':'Invitados de Experience','HR_ORG_LBL_USER_SEARCH':'Nombre o correo','HR_ORG_LBL_GUEST_ROLE':'Acceso al kiosko público','HR_ORG_BTN_PREV':'Anterior','HR_ORG_BTN_NEXT':'Siguiente','HR_ORG_MSG_EMPTY_PAGE':'No hay registros en esta página.',
    'HR_ORG_HDR_BRANCHES':'Sucursales y geocercas','HR_ORG_HDR_SHIFTS':'Turnos laborales','HR_ORG_BTN_SITE':'Nueva sucursal','HR_ORG_BTN_SHIFT':'Nuevo turno','HR_ORG_ERR_SITE':'Indique nombre y código, coordenadas válidas en pareja y un radio positivo en metros.','HR_ORG_ERR_SHIFT':'Indique nombre, horarios distintos, tolerancia válida y al menos un día laboral sin repetir.',
    'HR_ORG_LBL_LAT':'Latitud','HR_ORG_LBL_LON':'Longitud','HR_ORG_LBL_RADIUS':'Radio (m)','HR_ORG_LBL_SITE_CODE':'Código de sucursal','HR_ORG_LBL_WORKDAYS':'Días laborales','HR_ORG_LBL_FROM':'Hora de entrada','HR_ORG_LBL_UNTIL':'Hora de salida','HR_ORG_LBL_TOLERANCE':'Tolerancia (min)','HR_ORG_LBL_NAME':'Nombre','HR_ORG_LBL_NO_DATE':'Sin próxima ejecución','HR_ORG_MSG_SELECT':'Seleccione un registro para editarlo.'
}
merge('labels/CustomLabels.labels-meta.xml', 'labels', 'fullName', {key:'<labels>'+tag('fullName',key)+tag('language','es')+tag('protected','false')+tag('shortDescription',key)+tag('value',value)+'</labels>' for key,value in texts.items()})
classes = ['HR_ControlCenterService','HR_RoleAdminService','HR_OrgCatalogService']
def apex(name, folder):
    xml(f'classes/{folder}/{name}.cls-meta.xml','ApexClass',tag('apiVersion','68.0')+tag('status','Active'))
for name in classes:
    apex(name,'oleada2_operacion')
    apex(name+'_Test','tests')
merge('permissionsets/HR_Admin_PS.permissionset-meta.xml','classAccesses','apexClass',{name:'<classAccesses>'+tag('apexClass',name)+tag('enabled','true')+'</classAccesses>' for name in classes})
for name in ['hrControlCenter','hrRoleAdmin','hrOrgCatalogAdmin']:
    xml(f'lwc/{name}/{name}.js-meta.xml','LightningComponentBundle',tag('apiVersion','68.0')+tag('isExposed','false'))