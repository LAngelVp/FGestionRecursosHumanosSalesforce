public with sharing class HR_RoleAdminService {
    private enum Managed { HR_Admin_PS,HR_Nomina_PS,HR_Gerente_PS,HR_Empleado_PS,HR_Kiosk_PS,HR_Kiosk_Guest_PS }
    private enum IdentityKind { Standard,Guest }
    private static void authorize(){if(!FeatureManagement.checkPermission('HR_Manage_Enterprise')){throw HR_Operations.problem(System.Label.HR_ORG_ERR_CENTER);}}
    private static AuraHandledException invalid(){return HR_Operations.problem(System.Label.HR_ORG_ERR_ROLE);}
    private static String kind(Boolean guest){String configured=(String)HR_PolicyService.settings('CCPlatform').get(guest?'guest':'internal');if(configured!=(guest?IdentityKind.Guest.name():IdentityKind.Standard.name())){throw invalid();}return configured;}
    private static Boolean isGuestSet(String name){return name==Managed.HR_Kiosk_Guest_PS.name();}
    private static Map<String,PermissionSet> managed(Boolean core){
        Map<String,Object> catalogue=HR_PolicyService.settings(core?'CoreRoles':'CCRoles');Set<String> names=new Set<String>();
        if(core){names.addAll(new Set<String>{Managed.HR_Admin_PS.name(),Managed.HR_Gerente_PS.name(),Managed.HR_Empleado_PS.name(),'HR_Legal_Confidential_PS'});}else{for(Managed value:Managed.values()){names.add(value.name());}}
        Set<String> configured=new Set<String>();for(Object value:catalogue.values()){configured.add((String)value);}if(names!=configured || names.size()!=catalogue.size()){throw invalid();}
        Schema.DescribeSObjectResult schema=HR_Employee__c.SObjectType.getDescribe();String prefix=schema.getName().removeEnd(schema.getLocalName()).removeEnd('__');
        Map<String,PermissionSet> result=new Map<String,PermissionSet>();List<SObject> rows=HR_DynamicSelector.executeQuery('CCManagedSets',new Map<String,Object>{'names'=>names,'owned'=>false,'ns'=>String.isBlank(prefix)?null:prefix});
        Map<String,PermissionSet> byName=new Map<String,PermissionSet>();for(SObject item:rows){PermissionSet role=(PermissionSet)item;byName.put(role.Name,role);}for(String key:catalogue.keySet()){PermissionSet role=byName.get((String)catalogue.get(key));if(role==null){throw invalid();}result.put(key,role);}return result;
    }
    private static List<SObject> assignments(Set<Id> users,Set<Id> sets){return HR_PayrollData.window('CCAssignments',new Map<String,Object>{'users'=>users,'sets'=>sets,'empty'=>null});}
    private static String pattern(String search){if(String.isBlank(search)){return null;}if(search.length()>User.Name.getDescribe().getLength()){throw invalid();}return '%'+search.trim().replace('\\','\\\\').replace('%','\\%').replace('_','\\_')+'%';}
    @AuraEnabled(cacheable=true) public static Map<String,Object> searchUsers(String search,Id afterId,Boolean guests){
        return searchCatalogue(search,afterId,guests,false);
    }
    public static Map<String,Object> searchCatalogue(String search,Id afterId,Boolean guests,Boolean core){
        authorize();Boolean guest=guests==true;if(afterId!=null && afterId.getSObjectType()!=User.SObjectType){throw invalid();}
        Map<String,PermissionSet> roles=managed(core);List<Map<String,Object>> options=new List<Map<String,Object>>();Map<Id,String> keys=new Map<Id,String>();List<String> ordered=new List<String>(roles.keySet());ordered.sort();
        for(String key:ordered){PermissionSet setRow=roles.get(key);if(isGuestSet(setRow.Name)==guest){keys.put(setRow.Id,key);options.add(new Map<String,Object>{'key'=>key,'label'=>setRow.Label});}}
        List<SObject> rows=HR_DynamicSelector.executeQuery('CCUsers',new Map<String,Object>{'active'=>true,'kinds'=>new Set<String>{kind(guest)},'needle'=>pattern(search),'cursor'=>afterId});
        Integer limitValue=HR_ConfigService.queryLimit(HR_Query_Config__mdt.getInstance('CCUsers').Query_Limit__c);if(limitValue<2){throw invalid();}Boolean more=rows.size()==limitValue;if(more){rows.remove(rows.size()-1);}
        Map<Id,Set<String>> assigned=new Map<Id,Set<String>>();for(SObject item:rows){assigned.put(item.Id,new Set<String>());}if(!assigned.isEmpty()){
            for(SObject item:assignments(assigned.keySet(),keys.keySet())){PermissionSetAssignment grant=(PermissionSetAssignment)item;if(grant.IsActive){assigned.get(grant.AssigneeId).add(keys.get(grant.PermissionSetId));}}
        }
        List<Map<String,Object>> people=new List<Map<String,Object>>();for(SObject item:rows){User person=(User)item;people.add(new Map<String,Object>{'id'=>person.Id,'name'=>person.Name,'email'=>person.Email,'self'=>person.Id==UserInfo.getUserId(),'roles'=>new List<String>(assigned.get(person.Id))});}
        return new Map<String,Object>{'users'=>people,'roles'=>options,'afterId'=>more?rows[rows.size()-1].Id:null};
    }
    @TestVisible private static Boolean licenseIssue(StatusCode code,String description){
        String text=description==null?'':description.toLowerCase();
        return code==StatusCode.LICENSE_LIMIT_EXCEEDED || text.contains('license') || text.contains('licencia');
    }
    private static void checkDml(Boolean success,Database.Error[] errors){
        if(success){return;}
        for(Database.Error error:errors){if(licenseIssue(error.getStatusCode(),error.getMessage())){throw HR_Operations.problem(System.Label.HR_ORG_ERR_LICENSE);}}
        throw invalid();
    }
    @AuraEnabled public static Boolean setRole(Id userId,String roleKey,Boolean enabled){
        return changeCatalogue(userId,roleKey,enabled,false);
    }
    public static Boolean changeCatalogue(Id userId,String roleKey,Boolean enabled,Boolean core){
        authorize();if(userId==null || userId.getSObjectType()!=User.SObjectType || enabled==null){throw invalid();}
        PermissionSet role=managed(core).get(roleKey);if(role==null){throw invalid();}if(!enabled && userId==UserInfo.getUserId() && role.Name==Managed.HR_Admin_PS.name()){throw HR_Operations.problem(System.Label.HR_ORG_ERR_SELF_ROLE);}
        if(role.Name!=Managed.HR_Admin_PS.name()){return applyRole(userId,role,enabled);}
        Savepoint checkpoint=Database.setSavepoint();try{Boolean changed=applyRole(userId,role,enabled);syncCompliance(role.Id);return changed;}
        catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{Database.releaseSavepoint(checkpoint);}
    }
    public static Integer syncComplianceAdmins(){authorize();return syncCompliance(managed(true).get('admin').Id);}
    private static Integer syncCompliance(Id roleId){
        Map<String,Object> settings=HR_PolicyService.settings('AckPrincipals');List<SObject> groups=HR_DynamicSelector.executeQuery('HiringQueues',new Map<String,Object>{'names'=>new Set<String>{(String)settings.get('readers')},'kind'=>settings.get('groupType')});
        if(groups.size()!=1){throw invalid();}Id groupId=groups[0].Id;Set<Id> admins=new Set<Id>();
        for(SObject item:HR_ServiceRequestService.window('AckAdminAssignments',new Map<String,Object>{'role'=>roleId,'active'=>true,'empty'=>null})){admins.add(((PermissionSetAssignment)item).AssigneeId);}
        List<SObject> revoke=new List<SObject>();for(SObject item:HR_ServiceRequestService.window('AckAdminMembers',new Map<String,Object>{'team'=>groupId})){if(!admins.remove(((GroupMember)item).UserOrGroupId)){revoke.add(item);}}
        List<GroupMember> grant=new List<GroupMember>();for(Id assignee:admins){grant.add(new GroupMember(GroupId=groupId,UserOrGroupId=assignee));}
        if(!revoke.isEmpty()){Database.delete(revoke,true,AccessLevel.USER_MODE);}if(!grant.isEmpty()){Database.insert(grant,true,AccessLevel.USER_MODE);}return revoke.size()+grant.size();
    }
    private static Boolean applyRole(Id userId,PermissionSet role,Boolean enabled){
        List<SObject> people=HR_DynamicSelector.executeQuery('CCTargetUser',new Map<String,Object>{'target'=>userId,'active'=>true});if(people.isEmpty() || ((User)people[0]).UserType!=kind(isGuestSet(role.Name))){throw invalid();}
        List<SObject> found=assignments(new Set<Id>{userId},new Set<Id>{role.Id});if(found.size()>1){throw invalid();}PermissionSetAssignment existing=found.isEmpty()?null:(PermissionSetAssignment)found[0];
        if((enabled && existing!=null && existing.IsActive) || (!enabled && existing==null)){return false;}
        Id assignmentId;try{
            if(enabled && existing==null){Database.SaveResult result=Database.insert(new PermissionSetAssignment(AssigneeId=userId,PermissionSetId=role.Id),false,AccessLevel.USER_MODE);checkDml(result.isSuccess(),result.getErrors());assignmentId=result.getId();}
            else if(enabled){Database.SaveResult result=Database.update(new PermissionSetAssignment(Id=existing.Id,ExpirationDate=null),false,AccessLevel.USER_MODE);checkDml(result.isSuccess(),result.getErrors());assignmentId=existing.Id;}
            else{Database.DeleteResult result=Database.delete(existing.Id,false,AccessLevel.USER_MODE);checkDml(result.isSuccess(),result.getErrors());assignmentId=existing.Id;}
        }catch(DmlException failed){
            for(Integer index=0;index<failed.getNumDml();index++){if(licenseIssue(failed.getDmlType(index),failed.getDmlMessage(index))){throw HR_Operations.problem(System.Label.HR_ORG_ERR_LICENSE);}}
            throw invalid();
        }catch(SecurityException inaccessible){throw invalid();}
        System.enqueueJob(new AuditChange(assignmentId,userId,role.Name,enabled));return true;
    }
    private with sharing class AuditChange implements Queueable {
        private Id assignmentId,subject,actor;private String role;private Boolean grant;private Datetime stamp;
        AuditChange(Id assignmentId,Id subject,String role,Boolean grant){this.assignmentId=assignmentId;this.subject=subject;this.role=role;this.grant=grant;actor=UserInfo.getUserId();stamp=System.now();}
        public void execute(QueueableContext context){HR_AuditService.append(new List<SObject>{new HR_Audit_Log__c(HR_Object_Name__c=PermissionSetAssignment.SObjectType.getDescribe().getName(),HR_Record_Id__c=String.valueOf(assignmentId),HR_Action__c=HR_ConfigService.getText(grant?'AuditCreate':'AuditDelete'),HR_Executed_By__c=actor,HR_Timestamp__c=stamp,HR_Field_Changes_JSON__c=JSON.serialize(new Map<String,Object>{'user'=>subject,'role'=>role,'granted'=>grant}))});}
    }
}