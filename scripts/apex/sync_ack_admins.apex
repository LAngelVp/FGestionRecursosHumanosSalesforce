HR_RoleAdminService.syncComplianceAdmins();
if(HR_RoleAdminService.syncComplianceAdmins()!=0){throw HR_Exception.invalidConfig();}
System.debug(LoggingLevel.INFO,'HR10_ADMINS_VERIFIED');