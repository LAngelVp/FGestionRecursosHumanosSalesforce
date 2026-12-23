public with sharing class HR_BulkImportSchema {
    public static final Map<String,Schema.SObjectType> TYPES=new Map<String,Schema.SObjectType>{'branch'=>HR_Branch__c.SObjectType,'department'=>HR_Department__c.SObjectType,'position'=>HR_Position__c.SObjectType,'employee'=>HR_Employee__c.SObjectType};
    private static final Set<String> SUPPORTED=new Set<String>{'STRING','EMAIL','PHONE','DATE','DATETIME','DOUBLE','CURRENCY','PERCENT','INTEGER','BOOLEAN','PICKLIST','MULTIPICKLIST','REFERENCE','TEXTAREA','URL'};
    private static Map<String,Entity> cache=new Map<String,Entity>();
    public static AuraHandledException invalid(){return HR_Operations.problem(System.Label.HR_CORE_ERR_DATA);}
    public static String fold(String value){return value==null?'':value.trim().toLowerCase().replaceAll('[áàäâãå]','a').replaceAll('[éèëê]','e').replaceAll('[íìïî]','i').replaceAll('[óòöôõ]','o').replaceAll('[úùüû]','u').replace('ñ','n').replace('ç','c').replaceAll('[\\u0300-\\u036f]','');}
    public static String shortName(String api){return api.startsWith('HR_')&&api.endsWith('__c')?api.substring(3,api.length()-3):api;}
    public class Field implements Comparable {
        public String apiName,label,dataType,referenceEntity,referenceMode,semantic;public Boolean required,externalKey,sensitive,canCreate,canUpdate;
        public Integer maxLength,precision,scale;public Schema.SObjectField token;public Schema.SObjectType target;
        public List<String> aliases=new List<String>();public List<Map<String,String>> picklistValues=new List<Map<String,String>>();public Map<String,String> choices=new Map<String,String>();
        private Integer rank(){return externalKey?0:required?1:target!=null?2:3;}
        public Integer compareTo(Object other){Field peer=(Field)other;Integer difference=rank()-peer.rank();if(difference!=0){return difference;}Integer order=fold(label).compareTo(fold(peer.label));return order==0?apiName.compareTo(peer.apiName):order;}
        public Map<String,Object> describe(){return new Map<String,Object>{'apiName'=>apiName,'qualifiedName'=>token.getDescribe().getName(),'label'=>label,'dataType'=>dataType,'required'=>required,'externalKey'=>externalKey,'maxLength'=>maxLength,'precision'=>precision,'scale'=>scale,'picklistValues'=>picklistValues,'referenceEntity'=>referenceEntity,'referenceMode'=>referenceMode,'sensitive'=>sensitive,'aliases'=>aliases,'createable'=>canCreate,'updateable'=>canUpdate,'semantic'=>semantic};}
    }
    public class Entity {
        public String key,plan,externalKey;public Schema.SObjectType token;public List<Field> ordered=new List<Field>();public Map<String,Field> fields=new Map<String,Field>();
        public Map<String,Object> describe(){List<Map<String,Object>> result=new List<Map<String,Object>>();for(Field field:ordered){result.add(field.describe());}String tree=(String)HR_PolicyService.settings('BulkHierarchy').get(key);return new Map<String,Object>{'entityKey'=>key,'objectApiName'=>token.getDescribe().getName(),'label'=>token.getDescribe().getLabelPlural(),'fields'=>result,'hierarchyField'=>tree==null?null:tree.substringBefore(','),'limits'=>HR_PolicyService.settings('BulkLimits')};}
        public Map<String,Field> mapColumns(Map<String,String> supplied){
            Map<String,Object> limits=HR_PolicyService.settings('BulkLimits');if(supplied==null||supplied.size()>(Integer)limits.get('columns')){throw invalid();}Map<String,Field> mapped=new Map<String,Field>();Set<String> assigned=new Set<String>(),headers=new Set<String>();
            for(String header:supplied.keySet()){if(String.isBlank(header)||header.length()>(Integer)limits.get('headerLength')||!headers.add(fold(header))){throw invalid();}String destination=supplied.get(header);if(String.isBlank(destination)){continue;}
                Field field=fields.get(destination);if(field==null){for(Field candidate:ordered){if(candidate.token.getDescribe().getName().equals(destination)){field=candidate;break;}}}
                if(field==null||!assigned.add(field.apiName)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}mapped.put(header,field);}
            for(Field field:ordered){if(field.required&&!assigned.contains(field.apiName)){throw HR_Operations.problem(System.Label.HR_UX_ERR_REQUIRED);}}return mapped;
        }
        public Map<String,String> suggest(List<String> headers){
            Map<String,String> result=new Map<String,String>();for(String header:headers){String wanted=fold(header),winner;Integer best=0;
                for(Field field:ordered){Integer rank=0;if(wanted==fold(field.apiName)||wanted==fold(field.token.getDescribe().getName())){rank=3;}else if(wanted==fold(field.label)){rank=2;}else{for(String alias:field.aliases){if(wanted==fold(alias)){rank=1;break;}}}
                    if(rank>best){winner=field.apiName;best=rank;}else if(rank>0&&rank==best){winner=null;}}
                result.put(header,winner);
            }return result;
        }
    }
    public static Entity get(String key){
        HR_PolicyService.authorize();if(!TYPES.containsKey(key)){throw invalid();}String cacheKey=UserInfo.getUserId()+':'+key;if(cache.containsKey(cacheKey)){return cache.get(cacheKey);}
        List<String> config=((String)HR_PolicyService.settings('BulkEntities').get(key)).split(',');Entity result=new Entity();result.key=key;result.plan=config[0];result.externalKey=config[1];
        HR_Query_Config__mdt plan=HR_Query_Config__mdt.getInstance(result.plan);result.token=plan==null?null:HR_NamespaceUtil.objectType(plan.Object_API_Name__c);
        if(result.token!=TYPES.get(key)||!plan.Is_Active__c){throw invalid();}Schema.DescribeSObjectResult obj=result.token.getDescribe();if(!obj.isAccessible()||!(obj.isCreateable()||obj.isUpdateable())){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}
        Set<String> mandatory=new Set<String>(((String)HR_PolicyService.settings('BulkRequired').get(key)).split(','));Map<String,Object> policy=HR_PolicyService.settings('BulkFieldPolicy');Set<String> hidden=new Set<String>(((String)policy.get('exclude')).split(',')),privateNames=new Set<String>(((String)policy.get('sensitive')).split(','));Pattern technical=Pattern.compile((String)policy.get('technical'));
        Map<String,Object> aliases=new Map<String,Object>(HR_PolicyService.settings('BulkAliasOrg'));aliases.putAll(HR_PolicyService.settings('BulkAliasStaff'));
        for(Schema.SObjectField token:obj.fields.getMap().values()){
            Schema.DescribeFieldResult info=token.getDescribe();String api=info.getLocalName(),shortKey=shortName(api),type=String.valueOf(info.getType()).toUpperCase();
            if((!info.isCustom()&&api!='Name'&&api!='CurrencyIsoCode'&&!api.endsWith('__s'))||info.isCalculated()||info.isAutoNumber()||!info.isAccessible()||hidden.contains(shortKey)||technical.matcher(shortKey).find()){continue;}
            Field field=new Field();field.canCreate=obj.isCreateable()&&info.isCreateable();field.canUpdate=obj.isUpdateable()&&info.isUpdateable();field.sensitive=privateNames.contains(shortKey)||type=='ENCRYPTEDSTRING';
            if(!(field.canCreate||field.canUpdate)||(field.sensitive&&!field.canUpdate)){continue;}
            field.dataType=type=='ENCRYPTEDSTRING'?'STRING':type=='LONG'?'INTEGER':type;if(!SUPPORTED.contains(field.dataType)){continue;}
            if(type=='REFERENCE'){List<Schema.SObjectType> refs=info.getReferenceTo();if(refs.size()!=1||!refs[0].getDescribe().isAccessible()){continue;}field.target=refs[0];field.referenceMode='id';field.referenceEntity=refs[0].getDescribe().getName();for(String entity:TYPES.keySet()){if(TYPES.get(entity)==field.target){field.referenceMode='code';field.referenceEntity=entity;break;}}}
            field.apiName=api;field.token=token;field.label=info.getLabel();field.externalKey=api==result.externalKey;field.required=field.externalKey||mandatory.contains(shortKey)||(!info.isNillable()&&!info.isDefaultedOnCreate());field.semantic=shortKey;
            field.maxLength=info.getLength();field.precision=info.getPrecision();field.scale=info.getScale();field.aliases.add(shortKey.replace('_',' '));if(aliases.containsKey(shortKey)){field.aliases.addAll(((String)aliases.get(shortKey)).split(','));}
            if(type=='PICKLIST'||type=='MULTIPICKLIST'){for(Schema.PicklistEntry option:info.getPicklistValues()){if(!option.isActive()){continue;}field.picklistValues.add(new Map<String,String>{'value'=>option.getValue(),'label'=>option.getLabel()});for(String spelling:new List<String>{option.getValue(),option.getLabel()}){String folded=fold(spelling);if(field.choices.containsKey(folded)&&field.choices.get(folded)!=option.getValue()){field.choices.put(folded,null);}else{field.choices.put(folded,option.getValue());}}}}
            result.ordered.add(field);result.fields.put(api,field);
        }
        Field external=result.fields.get(result.externalKey);if(external==null||!external.token.getDescribe().isExternalId()||!external.token.getDescribe().isUnique()){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}
        for(String name:mandatory){if(!result.fields.containsKey(name=='Name'?name:'HR_'+name+'__c')){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}}
        result.ordered.sort();cache.put(cacheKey,result);return result;
    }
    private static final Pattern CODE=Pattern.compile('[A-Za-z0-9_-]{2,40}'),PERSON=Pattern.compile('[\\p{L}\\p{M}][\\p{L}\\p{M} .\'’-]{1,79}'),MAIL=Pattern.compile('[^\\s@]+@[^\\s@]+\\.[^\\s@]{2,}'),NUMERIC_PATTERN=Pattern.compile('[+-]?[0-9]+(?:\\.[0-9]+)?');
    private static final Set<String> TRUE_VALUES=new Set<String>{'true','1','si','yes'},FALSE_VALUES=new Set<String>{'false','0','no'},NUMERIC_TYPES=new Set<String>{'INTEGER','DOUBLE','CURRENCY','PERCENT'},PERSON_NAMES=new Set<String>{'First_Name','Last_Name','Legal_Name'};
    private static final Pattern MEX_TAX=Pattern.compile('[A-ZÑ&]{3,4}[0-9]{6}[A-Z0-9]{3}'),MEX_NSS=Pattern.compile('[0-9]{11}'),MEX_POSTAL=Pattern.compile('[0-9]{5}'),INTERNATIONAL=Pattern.compile('[A-Z0-9]+(?:[ -][A-Z0-9]+)*'),BANK=Pattern.compile('[0-9]{10,18}'),ISO_DATE=Pattern.compile('\\d{4}-\\d{2}-\\d{2}');
    private static final Map<String,Pattern> FISCAL_PATTERNS=new Map<String,Pattern>{'Tax_ID'=>MEX_TAX,'RFC'=>MEX_TAX,'CURP'=>Pattern.compile('[A-Z]{4}[0-9]{6}[HM][A-Z]{5}[A-Z0-9][0-9]'),'SSN'=>MEX_NSS,'NSS'=>MEX_NSS,'Postal_Code'=>MEX_POSTAL,'Zip_Code'=>MEX_POSTAL,'CP'=>MEX_POSTAL};
    private static AuraHandledException badFormat(){return HR_Operations.problem(System.Label.HR_UX_ERR_FORMAT);}
    public static Boolean validCode(String value){return value!=null&&CODE.matcher(value).matches();}
    public static Object scalar(Field field,String raw,String country){
        String text=raw.trim(),kind=field.dataType,name=field.semantic;
        if(field.externalKey){if(!validCode(text)){throw HR_Operations.problem(System.Label.HR_UX_ERR_CODE);}return text.toUpperCase();}
        if(kind=='BOOLEAN'){String flag=fold(text);if(TRUE_VALUES.contains(flag)){return true;}if(FALSE_VALUES.contains(flag)){return false;}throw badFormat();}
        if(kind=='PICKLIST'||kind=='MULTIPICKLIST'){List<String> values=new List<String>();Set<String> used=new Set<String>();if(text.startsWith(';')||text.endsWith(';')){throw badFormat();}
            for(String option:(kind=='PICKLIST'?new List<String>{text}:text.split(';'))){String api=field.choices.get(fold(option));if(api==null||!used.add(api)){throw badFormat();}values.add(api);}return String.join(values,';');}
        if(kind=='DATE'||kind=='DATETIME'){try{
            if(kind=='DATE'){if(!ISO_DATE.matcher(text).matches()){throw badFormat();}Date day=Date.valueOf(text);if(String.valueOf(day)!=text){throw badFormat();}return day;}
            if(!Pattern.matches('\\d{4}-\\d{2}-\\d{2}T(?:[01]\\d|2[0-3]):[0-5]\\d:[0-5]\\d(?:\\.\\d{1,3})?(?:Z|[+-](?:0\\d|1[0-3]):[0-5]\\d|[+-]14:00)',text)||String.valueOf(Date.valueOf(text.left(10)))!=text.left(10)){throw badFormat();}return (Datetime)JSON.deserialize(JSON.serialize(text),Datetime.class);
        }catch(Exception failed){throw badFormat();}}
        if(NUMERIC_TYPES.contains(kind)){
            if(!NUMERIC_PATTERN.matcher(text).matches()){throw badFormat();}String absolute=text.replaceFirst('^[+-]','');Integer dot=absolute.indexOf('.');String whole=(dot<0?absolute:absolute.left(dot)).replaceFirst('^0+','');Integer fraction=dot<0?0:absolute.length()-dot-1;
            if((field.precision>0&&whole.length()>field.precision-field.scale)||fraction>field.scale){throw badFormat();}
            try{Decimal numeric=Decimal.valueOf(text);if((kind=='PERCENT'&&(numeric<0||numeric>100))||(kind=='CURRENCY'&&numeric<0)||(name=='Geofence_Radius_Meters'&&numeric<=0)||(name=='Headcount_Budget'&&numeric<0)||(name.endsWith('__Latitude__s')&&numeric.abs()>90)||(name.endsWith('__Longitude__s')&&numeric.abs()>180)){throw badFormat();}
                if(kind=='INTEGER'){if(field.token!=null&&field.token.getDescribe().getType()==Schema.DisplayType.Long){return Long.valueOf(text);}return Integer.valueOf(text);}return numeric;
            }catch(Exception failed){throw badFormat();}}
        if(field.maxLength>0&&text.length()>field.maxLength){throw badFormat();}
        if(kind=='EMAIL'&&!MAIL.matcher(text).matches()){throw HR_Operations.problem(System.Label.HR_UX_ERR_EMAIL);}
        if(kind=='PHONE'&&(!Pattern.matches('[+0-9 ()-]{10,15}',text)||!Pattern.matches('.*[0-9].*',text))){throw HR_Operations.problem(System.Label.HR_UX_ERR_PHONE);}
        if(kind=='URL'&&!Pattern.matches('(?i)https?://[^\\s/?#]+[^\\s]*',text)){throw HR_Operations.problem(System.Label.HR_UX_ERR_URL);}
        if(PERSON_NAMES.contains(name)&&!PERSON.matcher(text).matches()){throw HR_Operations.problem(System.Label.HR_UX_ERR_NAME);}
        if(name=='Country'||name=='Country_Code'){text=text.toUpperCase();if(!Pattern.matches('[A-Z]{2,5}',text)){throw badFormat();}}
        if(FISCAL_PATTERNS.containsKey(name)){text=text.toUpperCase();if(!(country=='MX'?FISCAL_PATTERNS.get(name):INTERNATIONAL).matcher(text).matches()){throw badFormat();}}
        if(name=='Bank_Account'&&!BANK.matcher(text).matches()){throw badFormat();}return text;
    }
}