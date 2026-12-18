public without sharing class HR_PublicKioskService {
    @TestVisible private static String lastFailureType;
    @AuraEnabled(cacheable=true) public static Integer pinLimit(){return HR_PayrollData.amount('PinMaxLength');}
    public static Map<String,Object> failure(){return new Map<String,Object>{'ok'=>false,'employeeName'=>null,'eventLabel'=>null,'timeLabel'=>null,'error'=>System.Label.HR_ASI_ERR_DEVICE};}
    @AuraEnabled public static Map<String,Object> punch(String deviceToken,String pin,Decimal lat,Decimal lon){return relay(deviceToken,pin,lat,lon,false);}
    @AuraEnabled public static Boolean pair(String deviceToken){return relay(deviceToken,null,null,null,true).get('ok')==true;}
    private static Map<String,Object> relay(String token,String pin,Decimal lat,Decimal lon,Boolean pairing){
        if(String.isBlank(token) || token.length()!=2*Integer.valueOf(HR_ConfigService.getText('TabletTokenBytes')) || !Pattern.matches('[a-f0-9]+',token) || (!pairing && (String.isBlank(pin) || pin.length()>HR_PayrollData.amount('PinMaxLength') || !Pattern.matches('[0-9]+',pin)))){return failure();}
        try{Map<String,Object> config=HR_PolicyService.settings('TabletTransport');HttpRequest call=new HttpRequest();call.setMethod('POST');call.setEndpoint((String)config.get('endpoint'));call.setTimeout((Integer)config.get('timeout'));call.setHeader('Content-Type','application/json');call.setHeader('X-HR-Org',UserInfo.getOrganizationId());call.setBody(JSON.serialize(new Map<String,Object>{'deviceToken'=>token,'pin'=>pin,'lat'=>lat,'lon'=>lon,'pairing'=>pairing}));HttpResponse response=new Http().send(call);if(response.getStatusCode()!=200 || response.getBodyAsBlob().size()>(Integer)config.get('maxBody')){return failure();}
            Map<String,Object> data=(Map<String,Object>)JSON.deserializeUntyped(response.getBody());if(data.get('ok')!=true){Map<String,Object> result=failure();String error=(String)data.get('error');if(new Set<String>{System.Label.HR_ASI_ERR_PIN,System.Label.HR_ASI_ERR_LOCKED,System.Label.HR_ASI_ERR_GEO,System.Label.HR_ASI_ERR_CLOSED}.contains(error)){result.put('error',error);}return result;}
            Map<String,Object> result=failure();result.put('ok',true);result.put('error',null);if(!pairing){for(String field:new List<String>{'employeeName','eventLabel','timeLabel'}){String value=(String)data.get(field);if(String.isBlank(value)){return failure();}result.put(field,value);}}return result;
        }catch(Exception unavailable){lastFailureType=unavailable.getTypeName();return failure();}
    }
}