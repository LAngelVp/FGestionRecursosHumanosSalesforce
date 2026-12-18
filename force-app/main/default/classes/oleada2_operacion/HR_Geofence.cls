public with sharing class HR_Geofence {
    public static Double distance(Decimal lat,Decimal lon,Decimal siteLat,Decimal siteLon){
        Double rad=Math.PI/180;Double first=lat.doubleValue()*rad,second=siteLat.doubleValue()*rad;
        Double sinLat=Math.sin((first-second)/2),sinLon=Math.sin((lon-siteLon).doubleValue()*rad/2);
        Double chord=sinLat*sinLat+Math.cos(first)*Math.cos(second)*sinLon*sinLon;
        HR_System_Config__mdt radius=HR_System_Config__mdt.getInstance('EarthRadiusM');
        if(radius==null || !radius.Is_Active__c || radius.Numeric_Value__c==null || radius.Numeric_Value__c<=0){throw HR_Exception.invalidConfig();}
        return 2*radius.Numeric_Value__c.doubleValue()*Math.asin(Math.sqrt(Math.max(0.0,Math.min(1.0,chord))));
    }
    public static HR_Branch__c check(Id assigned,Id selected,Decimal lat,Decimal lon){
        if((lat==null)!=(lon==null) || (lat!=null && (lat.abs()>90 || lon.abs()>180))){throw HR_Operations.problem(System.Label.HR_ASI_ERR_GEO);}
        if(selected!=null && selected!=assigned){throw HR_Operations.problem(System.Label.HR_ASI_ERR_BRANCH);}if(assigned==null){return null;}
        List<SObject> rows=HR_DynamicSelector.executeQuery('BranchById',new Map<String,Object>{'branchId'=>assigned});
        if(rows.isEmpty() || !((HR_Branch__c)rows[0]).HR_Is_Active__c){throw HR_Operations.problem(System.Label.HR_ASI_ERR_BRANCH);}HR_Branch__c site=(HR_Branch__c)rows[0];
        HR_System_Config__mdt flag=HR_System_Config__mdt.getInstance('GeoEnabled');if(flag==null || !flag.Is_Active__c){throw HR_Exception.invalidConfig();}
        if(flag.Boolean_Value__c && site.HR_Geo_Location__Latitude__s!=null){if(lat==null || site.HR_Geofence_Radius_Meters__c==null || site.HR_Geofence_Radius_Meters__c<=0 || distance(lat,lon,site.HR_Geo_Location__Latitude__s,site.HR_Geo_Location__Longitude__s)>site.HR_Geofence_Radius_Meters__c){throw HR_Operations.problem(System.Label.HR_ASI_ERR_GEO);}}
        return site;
    }
}