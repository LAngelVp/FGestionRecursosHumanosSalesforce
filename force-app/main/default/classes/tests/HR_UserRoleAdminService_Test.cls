@isTest private with sharing class HR_UserRoleAdminService_Test {
    @isTest static void assignsRevokesLegalAndProtectsCurrentAdmin(){User subject=HR_TestDataFactory.minimumUser();Map<String,Object> page=HR_UserRoleAdminService.searchUsers(subject.LastName,null);List<Map<String,Object>> people=(List<Map<String,Object>>)page.get('users');Assert.areEqual(1,people.size());Assert.areEqual(subject.Id,people[0].get('id'));
        Set<String> keys=new Set<String>();for(Map<String,Object> role:(List<Map<String,Object>>)page.get('roles')){keys.add((String)role.get('key'));}Assert.areEqual(new Set<String>{'admin','leader','employee','legal'},keys);
        Test.startTest();Assert.isTrue(HR_UserRoleAdminService.setRole(subject.Id,'legal',true));Assert.isFalse(HR_UserRoleAdminService.setRole(subject.Id,'legal',true));page=HR_UserRoleAdminService.searchUsers(subject.LastName,null);people=(List<Map<String,Object>>)page.get('users');Assert.isTrue(((List<String>)people[0].get('roles')).contains('legal'));
        Assert.isTrue(HR_UserRoleAdminService.setRole(subject.Id,'legal',false));Assert.isFalse(HR_UserRoleAdminService.setRole(subject.Id,'legal',false));Test.stopTest();
        Assert.isTrue(HR_UserRoleAdminService.setRole(subject.Id,'admin',true));Assert.areEqual(0,HR_RoleAdminService.syncComplianceAdmins());
        Assert.isTrue(HR_UserRoleAdminService.setRole(subject.Id,'admin',false));Integer before=Limits.getDmlStatements();Assert.areEqual(0,HR_RoleAdminService.syncComplianceAdmins());Assert.areEqual(before,Limits.getDmlStatements());
        try{HR_UserRoleAdminService.setRole(UserInfo.getUserId(),'admin',false);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_ORG_ERR_SELF_ROLE,denied.getMessage());}
        try{HR_UserRoleAdminService.setRole(subject.Id,'payroll',true);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_ORG_ERR_ROLE,denied.getMessage());}
        System.runAs(subject){try{HR_UserRoleAdminService.searchUsers(null,null);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_ORG_ERR_CENTER,denied.getMessage());}}
    }
}