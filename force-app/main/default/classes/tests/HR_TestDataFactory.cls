@isTest
public with sharing class HR_TestDataFactory implements HR_ITriggerHandler {
    public static final Integer BULK_SIZE = 200;
    public static System.TriggerOperation lastOperation;
    public static List<SObject> lastNewRows;
    public static List<SObject> lastOldRows;
    public static Map<String,Object> lastContext;

    public static List<SObject> accounts(Integer count) {
        List<SObject> rows = new List<SObject>();
        for (Integer index = 0; index < count; index++) {
            rows.add(new Account(Name = 'HR-' + index));
        }
        return rows;
    }

    public static HR_Query_Config__mdt accountPlan() {
        return new HR_Query_Config__mdt(Object_API_Name__c = Account.SObjectType.getDescribe().getName(),
            Fields_CSV__c = Account.Id.getDescribe().getName() + ',' + Account.Name.getDescribe().getName(),
            Query_Limit__c = BULK_SIZE, Is_Active__c = true);
    }

    public static HR_Runtime_Handler__mdt handler(String name, String eventKey, Integer priority, Type implementation) {
        return new HR_Runtime_Handler__mdt(DeveloperName = name, Event_Key__c = eventKey,
            Apex_Class_Name__c = implementation.getName(), Execution_Order__c = priority, Is_Active__c = true);
    }

    public static User minimumUser() {
        return minimumUser(null);
    }

    public static User minimumUser(Id managerId) {
        List<SObject> profiles = HR_DynamicSelector.executeQuery('ProfileByName', new Map<String,Object>{
            'profileName' => HR_ConfigService.getText('TestMinimumProfile')
        });
        if (profiles.isEmpty()) {
            throw HR_Exception.invalidConfig();
        }
        String identity = 'hr.' + String.valueOf(Crypto.getRandomLong()).replace('-', '');
        User actor = new User(Alias = 'hrtest', LastName = identity, ProfileId = profiles[0].Id, ManagerId = managerId,
            Email = UserInfo.getUserEmail(), Username = identity + '@' + UserInfo.getUserEmail().substringAfter('@'),
            TimeZoneSidKey = UserInfo.getTimeZone().getID(), LocaleSidKey = UserInfo.getLocale(),
            EmailEncodingKey = 'UTF-8', LanguageLocaleKey = UserInfo.getLanguage());
        List<Database.SaveResult> results = Database.insert(new List<User>{actor}, false, AccessLevel.USER_MODE);
        for (Database.SaveResult result : results) {
            Assert.isTrue(result.isSuccess(), System.Label.HR_GEN_ERR_CONFIG);
        }
        return actor;
    }

    public static HR_Payroll_Rule__mdt sampleRule(Decimal fee) {
        return new HR_Payroll_Rule__mdt(Fixed_Fee__c = fee);
    }

    public static User limitedImportAdmin(){
        User actor=minimumUser();grantPersona(actor,'HR_Empleado_PS');
        PermissionSet limited=new PermissionSet(Name='HR_Import_Limited_Test',Label='Importación limitada de prueba');persist(new List<SObject>{limited});
        HR_Query_Config__mdt plan=new HR_Query_Config__mdt(Object_API_Name__c=CustomPermission.SObjectType.getDescribe().getName(),Fields_CSV__c='Id',Where_Clause__c='DeveloperName = :name AND NamespacePrefix = :ns',Query_Limit__c=HR_ConfigService.getDefaultQueryLimit(),Is_Active__c=true);
        List<SObject> permitted=HR_DynamicSelector.executePlan(plan,new Map<String,Object>{'name'=>'HR_Manage_Enterprise','ns'=>HR_NamespaceUtil.namespace()});Assert.areEqual(1,permitted.size());
        persist(new List<SObject>{new SetupEntityAccess(ParentId=limited.Id,SetupEntityId=permitted[0].Id)});
        List<SObject> objects=new List<SObject>();for(Schema.SObjectType token:HR_BulkImportSchema.TYPES.values()){Boolean employee=token==HR_Employee__c.SObjectType;objects.add(new ObjectPermissions(ParentId=limited.Id,SobjectType=token.getDescribe().getName(),PermissionsRead=true,PermissionsCreate=employee,PermissionsEdit=employee));}persist(objects);
        List<SObject> fields=new List<SObject>();for(Schema.SObjectField field:new List<Schema.SObjectField>{HR_Employee__c.HR_Employee_Code__c,HR_Employee__c.HR_First_Name__c,HR_Employee__c.HR_Last_Name__c,HR_Employee__c.HR_Tax_ID__c,HR_Employee__c.HR_Email__c,HR_Employee__c.HR_Hire_Date__c,HR_Employee__c.HR_Branch__c,HR_Employee__c.HR_Department__c,HR_Employee__c.HR_Position__c,HR_Employee__c.HR_Current_Salary__c}){
            if(field.getDescribe().isPermissionable()){String employee=HR_Employee__c.SObjectType.getDescribe().getName();fields.add(new FieldPermissions(ParentId=limited.Id,SobjectType=employee,Field=employee+'.'+field.getDescribe().getName(),PermissionsRead=true,PermissionsEdit=field!=HR_Employee__c.HR_Current_Salary__c));}}
        persist(fields);persist(new List<SObject>{new PermissionSetAssignment(AssigneeId=actor.Id,PermissionSetId=limited.Id)});return actor;
    }

    public static List<HR_Employee__c> employees(Integer count) {
        List<HR_Employee__c> rows = new List<HR_Employee__c>();
        for (Integer index = 0; index < count; index++) {
            rows.add(new HR_Employee__c(HR_First_Name__c = 'Prueba', HR_Last_Name__c = 'Synthetic-' + index,
                HR_Tax_ID__c = 'Test-' + index, HR_Current_Salary__c = 100, HR_Hire_Date__c = Date.today()));
        }
        return rows;
    }

    public static HR_Department__c department(String name) {
        return new HR_Department__c(Name = name);
    }
    public static List<HR_Employee__c> coreStaff(Integer count,Id leader){
        List<HR_Employee__c> staff=employees(count);for(Integer index=0;index<count;index++){
            HR_Employee__c person=staff[index];person.HR_Status__c=HR_ConfigService.getText('ActiveEmployee');person.HR_User__c=index==0?leader:null;
            person.OwnerId=leader==null?UserInfo.getUserId():leader;person.HR_Email__c='core.'+index+'@example.invalid';}
        persist(staff);if(count>1){HR_Operations.save(new HR_Employee__c(Id=staff[1].Id,HR_Manager__c=staff[0].Id),System.Label.HR_CORE_ERR_DATA);}return staff;
    }
    public static Blob corePdf(){return Blob.valueOf('%PDF-1.4\n%%EOF');}
    public static Id corePolicy(){return HR_CompanyPolicyService.publish('Documento de prueba','1','Privacidad',true,'Resumen de prueba','prueba.pdf',EncodingUtil.base64Encode(corePdf()));}
    public static HR_Branch__c branch(String code){HR_Branch__c site=new HR_Branch__c(Name=code,HR_Code__c=code,HR_Geo_Location__Latitude__s=19.43,HR_Geo_Location__Longitude__s=-99.13,HR_Geofence_Radius_Meters__c=200,HR_Timezone__c='America/Mexico_City');persist(new List<SObject>{site});return site;}

    public static HR_Contract__c contract(Id employee) {
        return new HR_Contract__c(HR_Employee__c=employee,HR_Start_Date__c=Date.today().addMonths(-1),HR_End_Date__c=Date.today());
    }
    public static HR_Position__c position(Id department) { return new HR_Position__c(Name='Puesto sintético',HR_Department__c=department); }

    public static HR_Shift__c shift(Time start, Time finish) {
        return new HR_Shift__c(Name = 'Turno test', HR_Start_Time__c = start, HR_End_Time__c = finish,
            HR_Tolerance_Minutes__c = 5, HR_Work_Days__c = '1;2;3;4;5;6;7');
    }

    public static HR_Employee__c activeEmployee(Id actor, Id shift, Id owner) {
        List<HR_Employee__c> records = employees(1); HR_Employee__c employee = records[0];
        employee.HR_User__c = actor; employee.HR_Shift__c = shift; employee.OwnerId = owner;
        employee.HR_Hire_Date__c = Date.today().addYears(-1); employee.HR_Status__c = HR_ConfigService.getText('ActiveEmployee');
        persist(records); return employee;
    }

    public static void shareEmployee(Id employee, Id manager) {
        persist(new List<SObject>{new HR_Employee__Share(ParentId = employee, UserOrGroupId = manager,
            AccessLevel = 'Edit', RowCause = Schema.HR_Employee__Share.RowCause.Manual)});
    }

    public static List<HR_Application__c> applications(Integer count, Id hiringManager) {
        HR_Job_Requisition__c opening = new HR_Job_Requisition__c(Name = 'Vacante de prueba', HR_Hiring_Manager__c = hiringManager);
        persist(new List<SObject>{opening});
        List<HR_Candidate__c> candidates = new List<HR_Candidate__c>();
        for (Integer index = 0; index < count; index++) {
            candidates.add(new HR_Candidate__c(HR_Full_Name__c = 'Candidato ' + index,
                HR_Email__c = 'candidate.' + index + '@example.invalid'));
        }
        persist(candidates);
        List<HR_Application__c> applications = new List<HR_Application__c>();
        for (HR_Candidate__c candidate : candidates) {
            applications.add(new HR_Application__c(HR_Job_Requisition__c = opening.Id, HR_Candidate__c = candidate.Id));
        }
        persist(applications);
        return applications;
    }

    public static HR_Training_Course__c course(Id owner, String name) {
        HR_Training_Course__c course = new HR_Training_Course__c(Name = name, OwnerId = owner, HR_Duration_Hours__c = 4,HR_Status__c=HR_ConfigService.getText('CoursePublished'));
        persist(new List<SObject>{course});
        return course;
    }

    public static List<SObject> byIds(Schema.SObjectType objectType, Set<Id> ids, List<Schema.SObjectField> fields) {
        List<String> names = new List<String>{'Id'};
        for (Schema.SObjectField field : fields) { names.add(field.getDescribe().getName()); }
        HR_Query_Config__mdt plan = new HR_Query_Config__mdt(Object_API_Name__c = objectType.getDescribe().getName(),
            Fields_CSV__c = String.join(names, ','), Where_Clause__c = 'Id IN :ids',
            Query_Limit__c = HR_ConfigService.getDefaultQueryLimit(), Is_Active__c = true);
        return HR_DynamicSelector.executePlan(plan, new Map<String,Object>{'ids' => ids});
    }

    public static HR_Payroll_Period__c payrollPeriod(String statusKey) {
        return payrollPeriod(statusKey,0);
    }
    public static HR_Payroll_Period__c payrollPeriod(String statusKey,Integer extraDays) {
        HR_Payroll_Rule__mdt rule=HR_Payroll_Rule__mdt.getInstance('PracticeTax2026');
        Date day=Date.newInstance(rule.Fiscal_Year__c.intValue(),6,15);
        HR_Payroll_Period__c period=new HR_Payroll_Period__c(Name='Periodo test',HR_Status__c=HR_PayrollData.text(statusKey),
            HR_Start_Date__c=day,HR_End_Date__c=day.addDays(extraDays),HR_Payment_Date__c=day.addDays(extraDays),HR_Country_Code__c=rule.Country_Code__c);
        persist(new List<SObject>{period}); return period;
    }

    public static HR_Payroll_Receipt__c payrollReceipt() {
        HR_Payroll_Period__c period=payrollPeriod('PayCalculated'); List<HR_Employee__c> staff=employees(1); persist(staff);
        HR_Payroll_Receipt__c receipt=new HR_Payroll_Receipt__c(HR_Payroll_Period__c=period.Id,HR_Employee__c=staff[0].Id,
            HR_Key__c=HR_Operations.key(period.Id,staff[0].Id),HR_Net_Pay__c=100,HR_Total_Perceptions__c=105,HR_Total_Deductions__c=5,
            HR_Stamp_Status__c=HR_PayrollData.text('PayPending'));
        persist(new List<SObject>{receipt}); return HR_PayrollData.receipt(receipt.Id,false);
    }

    public static HR_Integration_Config__mdt activeProvider(String configKey) {
        HR_Integration_Config__mdt provider=HR_Integration_Config__mdt.getInstance(HR_PayrollData.text(configKey)).clone(false,false,false,false);
        provider.Is_Active__c=true; return provider;
    }

    public with sharing class PayrollMock implements HttpCalloutMock {
        private HR_Integration_Config__mdt provider; private HR_Payroll_Receipt__c receipt; private Integer code;
        public Integer calls=0;
        public PayrollMock(HR_Integration_Config__mdt provider,HR_Payroll_Receipt__c receipt,Integer code) {
            this.provider=provider; this.receipt=receipt; this.code=code;
        }
        public HttpResponse respond(HttpRequest request) {
            calls++; Assert.areEqual('callout:'+provider.Named_Credential__c+provider.Endpoint_Path__c,request.getEndpoint());
            Assert.areEqual(provider.Http_Method__c,request.getMethod()); Assert.areEqual(provider.Provider_Key__c+':'+receipt.HR_Key__c,request.getHeader('Idempotency-Key'));
            Map<String,Object> body=(Map<String,Object>)JSON.deserializeUntyped(request.getBody());
            Assert.areEqual(new Set<String>{'receiptKey','net'},body.keySet()); Assert.areEqual(receipt.HR_Key__c,body.get('receiptKey'));
            HttpResponse result=new HttpResponse(); result.setStatusCode(code); result.setBody(JSON.serialize(new Map<String,Object>{'accepted'=>true,'reference'=>'test-reference'})); return result;
        }
    }

    public static void persist(List<SObject> rows) {
        List<Database.SaveResult> results = Database.insert(rows, false, AccessLevel.USER_MODE);
        for (Database.SaveResult result : results) {
            Assert.isTrue(result.isSuccess(), JSON.serialize(result.getErrors()));
        }
    }

    public static void grantPersona(User actor, String permissionName) {
        List<SObject> grants = HR_DynamicSelector.executeQuery('PermissionByName', new Map<String,Object>{'permissionName' => permissionName});
        Assert.isFalse(grants.isEmpty());
        persist(new List<SObject>{new PermissionSetAssignment(AssigneeId = actor.Id, PermissionSetId = grants[0].Id)});
    }

    public void execute(Map<String,Object> context) {
        lastContext = context;
        if (context.containsKey('operation')) {
            handle((System.TriggerOperation) context.get('operation'), (List<SObject>) context.get('newRows'),
                (List<SObject>) context.get('oldRows'));
        } else {
            ((List<String>) context.get('trace')).add(HR_TestDataFactory.class.getName());
        }
    }

    public void handle(System.TriggerOperation operation, List<SObject> newRows, List<SObject> oldRows) {
        lastOperation = operation;
        lastNewRows = newRows;
        lastOldRows = oldRows;
    }
}