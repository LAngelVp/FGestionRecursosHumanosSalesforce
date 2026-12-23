public inherited sharing class HR_NamespaceUtil {
    private static final Pattern LOCAL_CUSTOM=Pattern.compile('(?i)^[a-z][a-z0-9]*(?:_[a-z0-9]+)*__(?:c|r|mdt|share|e|x|b|latitude__s|longitude__s)$');
    private static final Pattern IDENTIFIER=Pattern.compile('(?i)^[a-z][a-z0-9_]*$');
    private static Boolean initialized=false;private static String cached;
    public static String namespace(){
        if(!initialized){cached=fromClass(HR_NamespaceUtil.class.getName());if(cached==null){Schema.DescribeSObjectResult own=HR_Employee__c.SObjectType.getDescribe();String full=own.getName(),local=own.getLocalName();if(full!=local&&full.endsWith('__'+local)){cached=full.substring(0,full.length()-local.length()-2);}}initialized=true;}return cached;
    }
    @TestVisible private static String fromClass(String full){return full!=null&&full.contains('.')?full.substringBefore('.'):null;}
    public static String apiName(String name){return qualify(namespace(),name);}
    public static Schema.SObjectType objectType(String local){
        if(String.isBlank(local)){return null;}String qualified=apiName(local.trim());Map<String,Schema.SObjectType> catalog=Schema.getGlobalDescribe();
        Schema.SObjectType token=catalog.get(qualified);if(token==null){token=catalog.get(local.trim());}return token!=null&&token.getDescribe().getName()==qualified?token:null;
    }
    @TestVisible private static String qualify(String prefix,String name){
        if(String.isBlank(name)||!IDENTIFIER.matcher(name).matches()){throw new HR_Exception(System.Label.HR_GEN_ERR_INVALID_QUERY);}
        return String.isNotBlank(prefix)&&LOCAL_CUSTOM.matcher(name).matches()?prefix+'__'+name:name;
    }
    public static String localEvent(String eventKey){return normalizeEvent(namespace(),eventKey);}
    @TestVisible private static String normalizeEvent(String prefix,String key){if(String.isBlank(prefix)||String.isBlank(key)){return key;}String start=prefix+'__';return key.toLowerCase().startsWith(start.toLowerCase())?key.substring(start.length()):key;}
    public static Type implementation(String className){return lookup(namespace(),className);}
    @TestVisible private static Type lookup(String prefix,String name){
        if(String.isBlank(name)){return null;}String local=name.trim();if(String.isNotBlank(prefix)&&local.toLowerCase().startsWith(prefix.toLowerCase()+'.')){local=local.substringAfter('.');}
        if(!IDENTIFIER.matcher(local).matches()){return null;}return String.isBlank(prefix)?Type.forName(local):Type.forName(prefix,local);
    }
}