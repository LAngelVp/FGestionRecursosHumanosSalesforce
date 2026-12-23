HR_PolicyService.authorize();
Integer before=Limits.getDmlStatements();
List<SObject> archive=HR_DynamicSelector.executeQuery('CoreAckHistory',new Map<String,Object>{'afterId'=>null});
Boolean complete=archive.size()<HR_Query_Config__mdt.getInstance('CoreAckHistory').Query_Limit__c;
if(Limits.getDmlStatements()!=before){throw HR_Exception.invalidConfig();}
System.debug(LoggingLevel.INFO,'HR10_ARCHIVE_COUNT='+archive.size()+';COMPLETE='+complete);