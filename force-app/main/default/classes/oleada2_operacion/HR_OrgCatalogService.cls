public with sharing class HR_OrgCatalogService {
    private static void authorize(){if(!FeatureManagement.checkPermission('HR_Manage_Enterprise')){throw HR_Operations.problem(System.Label.HR_ORG_ERR_CENTER);}}
    @AuraEnabled(cacheable=true) public static Map<String,Object> listRecords(String catalog,Id afterId){
        authorize();Boolean site=catalog=='branches';if(!site && catalog!='shifts'){throw HR_Operations.problem(System.Label.HR_ORG_ERR_CENTER);}if(afterId!=null && afterId.getSObjectType()!=(site?HR_Branch__c.SObjectType:HR_Shift__c.SObjectType)){throw HR_Operations.problem(System.Label.HR_ORG_ERR_CENTER);}
        String plan=site?'CCSites':'CCShifts';List<SObject> rows=HR_DynamicSelector.executeQuery(plan,new Map<String,Object>{'cursor'=>afterId});Integer limitValue=HR_ConfigService.queryLimit(HR_Query_Config__mdt.getInstance(plan).Query_Limit__c);if(limitValue<2){throw HR_Exception.invalidConfig();}Boolean more=rows.size()==limitValue;if(more){rows.remove(rows.size()-1);}
        return new Map<String,Object>{'records'=>rows,'afterId'=>more?rows[rows.size()-1].Id:null};
    }
    private static Boolean textFits(String value,Schema.SObjectField field){return String.isNotBlank(value) && value.trim().length()<=field.getDescribe().getLength();}
    private static Id persist(SObject row,String message){Boolean inserting=row.Id==null;HR_Operations.save(row,message);HR_PayrollData.evidence(row,inserting?'AuditCreate':'AuditUpdate');return row.Id;}
    @AuraEnabled public static Id saveBranch(HR_Branch__c input){
        authorize();if(input==null){throw HR_Operations.problem(System.Label.HR_ORG_ERR_SITE);}Decimal lat=input.HR_Geo_Location__Latitude__s,lon=input.HR_Geo_Location__Longitude__s,radius=input.HR_Geofence_Radius_Meters__c;
        if(!textFits(input.Name,HR_Branch__c.Name) || !textFits(input.HR_Code__c,HR_Branch__c.HR_Code__c) || input.HR_Is_Active__c==null || (lat==null)!=(lon==null) || (lat!=null && (lat.abs()>90 || lon.abs()>180)) || radius==null || radius<=0 || radius!=radius.round() || radius>=Math.pow(10,HR_Branch__c.HR_Geofence_Radius_Meters__c.getDescribe().getPrecision())){throw HR_Operations.problem(System.Label.HR_ORG_ERR_SITE);}
        return persist(new HR_Branch__c(Id=input.Id,Name=input.Name.trim(),HR_Code__c=input.HR_Code__c.trim(),HR_Is_Active__c=input.HR_Is_Active__c,HR_Geo_Location__Latitude__s=lat,HR_Geo_Location__Longitude__s=lon,HR_Geofence_Radius_Meters__c=radius),System.Label.HR_ORG_ERR_SITE);
    }
    @AuraEnabled public static Id saveShift(HR_Shift__c input){
        authorize();if(input==null || !textFits(input.Name,HR_Shift__c.Name) || input.HR_Start_Time__c==null || input.HR_End_Time__c==null || input.HR_Start_Time__c==input.HR_End_Time__c || input.HR_Tolerance_Minutes__c==null || input.HR_Tolerance_Minutes__c<0 || input.HR_Tolerance_Minutes__c>=24*60 || input.HR_Tolerance_Minutes__c!=input.HR_Tolerance_Minutes__c.round() || String.isBlank(input.HR_Work_Days__c) || input.HR_Work_Days__c.endsWith(';')){throw HR_Operations.problem(System.Label.HR_ORG_ERR_SHIFT);}
        List<String> valid=((String)HR_PolicyService.settings('CCPlatform').get('days')).split(',');Set<String> chosen=new Set<String>();for(String value:input.HR_Work_Days__c.split(';')){if(!valid.contains(value) || !chosen.add(value)){throw HR_Operations.problem(System.Label.HR_ORG_ERR_SHIFT);}}List<String> ordered=new List<String>(chosen);ordered.sort();
        if(input.HR_Tolerance_Minutes__c>=Math.pow(10,HR_Shift__c.HR_Tolerance_Minutes__c.getDescribe().getPrecision())){throw HR_Operations.problem(System.Label.HR_ORG_ERR_SHIFT);}
        return persist(new HR_Shift__c(Id=input.Id,Name=input.Name.trim(),HR_Start_Time__c=input.HR_Start_Time__c,HR_End_Time__c=input.HR_End_Time__c,HR_Tolerance_Minutes__c=input.HR_Tolerance_Minutes__c,HR_Work_Days__c=String.join(ordered,';')),System.Label.HR_ORG_ERR_SHIFT);
    }
}