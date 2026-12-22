public with sharing class HR_UserRoleAdminService {
    @AuraEnabled(cacheable=true) public static Map<String,Object> searchUsers(String search,Id afterId){
        return HR_RoleAdminService.searchCatalogue(search,afterId,false,true);
    }
    @AuraEnabled public static Boolean setRole(Id userId,String roleKey,Boolean enabled){
        return HR_RoleAdminService.changeCatalogue(userId,roleKey,enabled,true);
    }
}