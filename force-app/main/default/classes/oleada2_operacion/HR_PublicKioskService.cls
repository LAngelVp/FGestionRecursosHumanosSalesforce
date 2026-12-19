public with sharing class HR_PublicKioskService {
    @AuraEnabled public static Map<String,Object> pair(String deviceToken){return HR_TabletGateway.pair(deviceToken);}
    @AuraEnabled public static Map<String,Object> punch(String deviceToken,String pin,Decimal lat,Decimal lon){return HR_TabletGateway.punch(deviceToken,pin,lat,lon);}
}