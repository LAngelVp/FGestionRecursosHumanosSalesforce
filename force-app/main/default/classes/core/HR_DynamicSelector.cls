public with sharing class HR_DynamicSelector {
    private static final Integer CMDT_LONG_TEXT_PREFIX = 255;
    private static final Pattern PREDICATE = Pattern.compile('(?i)^([a-z][a-z0-9_.]*)\\s+(=|!=|<=|>=|<|>|IN|NOT\\s+IN|LIKE)\\s+:([a-z][a-z0-9_]*)$');
    private static final Pattern SORT_FIELD = Pattern.compile('(?i)^([a-z][a-z0-9_.]*)(?:\\s+(ASC|DESC))?$');
    private static final Integer MAX_PARENT_HOPS=5;

    public static List<SObject> executeQuery(String queryDevName, Map<String,Object> bindParams) {
        return executePlan(String.isBlank(queryDevName) ? null : HR_Query_Config__mdt.getInstance(queryDevName), bindParams);
    }

    public static List<SObject> lockRows(String queryDevName, Map<String,Object> bindParams) {
        return readPlan(HR_Query_Config__mdt.getInstance(queryDevName), bindParams, true);
    }

    public static List<SObject> referenceIds(Schema.SObjectType target,Set<Id> ids){
        if(ids.isEmpty()){return new List<SObject>();}HR_Query_Config__mdt source=HR_Query_Config__mdt.getInstance('BulkReferenceIds');
        if(target==null||source==null||source.Fields_CSV__c!='Id'||source.Where_Clause__c!='Id IN :ids'||String.isNotBlank(source.Optional_Filters__c)||String.isNotBlank(source.Order_By__c)){throw invalidQuery();}
        for(Id entry:ids){if(entry==null||entry.getSObjectType()!=target){throw invalidQuery();}}
        HR_Query_Config__mdt plan=source.clone(false,false,false,false);plan.Object_API_Name__c=target.getDescribe().getName();return executePlan(plan,new Map<String,Object>{'ids'=>ids});
    }

    private static HR_Exception invalidQuery() {
        return new HR_Exception(System.Label.HR_GEN_ERR_INVALID_QUERY);
    }

    private static Schema.DescribeFieldResult field(Map<String,Schema.SObjectField> fields, String name) {
        String qualified=HR_NamespaceUtil.apiName(name.trim());Schema.SObjectField token=fields.get(qualified);
        if(token==null){token=fields.get(name.trim());}
        if (token == null || token.getDescribe().getName()!=qualified || !token.getDescribe().isAccessible()) {
            throw invalidQuery();
        }
        return token.getDescribe();
    }
    private class FieldPath{String text;Schema.DescribeFieldResult leaf;}
    private static FieldPath path(Map<String,Schema.SObjectField> fields,String raw){
        String name=raw.trim();if(String.isBlank(name)||name.endsWith('.')||name.startsWith('.')||name.contains('..')){throw invalidQuery();}
        List<String> parts=name.split('\\.'),resolved=new List<String>();if(parts.size()>MAX_PARENT_HOPS+1){throw invalidQuery();}
        Map<String,Schema.SObjectField> available=fields;for(Integer index=0;index<parts.size()-1;index++){
            String segment=parts[index],qualified=HR_NamespaceUtil.apiName(segment);String lookup=segment.toLowerCase().endsWith('__r')?segment.substring(0,segment.length()-3)+'__c':segment+'Id';
            Schema.DescribeFieldResult reference=field(available,lookup);List<Schema.SObjectType> destinations=reference.getReferenceTo();
            if(reference.getType()!=Schema.DisplayType.Reference||destinations.size()!=1||String.isBlank(reference.getRelationshipName())||HR_NamespaceUtil.apiName(reference.getRelationshipName())!=qualified){throw invalidQuery();}
            Schema.DescribeSObjectResult target=destinations[0].getDescribe();if(!target.isAccessible()||!target.isQueryable()){throw invalidQuery();}
            resolved.add(qualified);available=target.fields.getMap();
        }
        FieldPath result=new FieldPath();result.leaf=field(available,parts[parts.size()-1]);resolved.add(result.leaf.getName());result.text=String.join(resolved,'.');return result;
    }

    @TestVisible
    private static List<SObject> executePlan(HR_Query_Config__mdt cfg, Map<String,Object> bindParams) {
        return readPlan(cfg, bindParams, false);
    }

    private static List<SObject> readPlan(HR_Query_Config__mdt cfg, Map<String,Object> bindParams, Boolean locking) {
        if (cfg == null || cfg.Is_Active__c != true) {
            throw new HR_Exception(System.Label.HR_GEN_ERR_QUERY_NOT_FOUND);
        }
        Schema.SObjectType token=HR_NamespaceUtil.objectType(cfg.Object_API_Name__c);
        if (token == null || !token.getDescribe().isQueryable() || !token.getDescribe().isAccessible()) {
            throw new HR_Exception(System.Label.HR_GEN_ERR_INVALID_OBJECT);
        }
        if (String.isBlank(cfg.Fields_CSV__c) || cfg.Fields_CSV__c.length() >= CMDT_LONG_TEXT_PREFIX ||
            (cfg.Where_Clause__c != null && cfg.Where_Clause__c.length() >= CMDT_LONG_TEXT_PREFIX)) {
            throw invalidQuery();
        }
        Schema.DescribeSObjectResult objectInfo = token.getDescribe();
        Map<String,Schema.SObjectField> fields = objectInfo.fields.getMap();
        List<String> projection = new List<String>();
        for (String part : cfg.Fields_CSV__c.split(',')) {
            projection.add(path(fields,part).text);
        }
        if (projection.isEmpty() || cfg.Fields_CSV__c.trim().endsWith(',')) {
            throw invalidQuery();
        }
        String statement = 'SELECT ' + String.join(projection, ',') + ' FROM ' + objectInfo.getName();
        Map<String,Object> bindings = bindParams == null ? new Map<String,Object>() : bindParams;
        List<String> terms = new List<String>();
        if (String.isNotBlank(cfg.Where_Clause__c)) {
            for (String part : cfg.Where_Clause__c.trim().split('(?i)\\s+AND\\s+')) {
                Matcher term = PREDICATE.matcher(part.trim());
                if (!term.matches() || !bindings.containsKey(term.group(3))) {
                    throw invalidQuery();
                }
                FieldPath filtered = path(fields, term.group(1));
                if (!filtered.leaf.isFilterable()) {
                    throw invalidQuery();
                }
                terms.add(filtered.text + ' ' + term.group(2).toUpperCase() + ' :' + term.group(3));
            }
        }
        if (String.isNotBlank(cfg.Optional_Filters__c)) {
            for (String groupSpec : cfg.Optional_Filters__c.split(';')) {
                List<String> alternatives = new List<String>();
                String parameter;
                for (String expression : groupSpec.split('\\|')) {
                    Matcher term = PREDICATE.matcher(expression.trim());
                    if (!term.matches() || !bindings.containsKey(term.group(3)) || (parameter != null && parameter != term.group(3))) { throw invalidQuery(); }
                    parameter = term.group(3);
                    FieldPath filtered = path(fields, term.group(1));
                    if (!filtered.leaf.isFilterable()) { throw invalidQuery(); }
                    alternatives.add(filtered.text + ' ' + term.group(2).toUpperCase() + ' :' + parameter);
                }
                if (parameter == null) { throw invalidQuery(); }
                if (bindings.get(parameter) != null) { terms.add('(' + String.join(alternatives, ' OR ') + ')'); }
            }
        }
        if (!terms.isEmpty()) { statement += ' WHERE ' + String.join(terms, ' AND '); }
        if (String.isNotBlank(cfg.Order_By__c)) {
            if (locking) { throw invalidQuery(); }
            List<String> ordering = new List<String>();
            for (String part : cfg.Order_By__c.split(',')) {
                Matcher item = SORT_FIELD.matcher(part.trim());
                if (!item.matches()) {
                    throw invalidQuery();
                }
                FieldPath sortedField = path(fields, item.group(1));
                if (!sortedField.leaf.isSortable()) {
                    throw invalidQuery();
                }
                ordering.add(sortedField.text + (item.group(2) == null ? '' : ' ' + item.group(2).toUpperCase()));
            }
            if (ordering.isEmpty() || cfg.Order_By__c.trim().endsWith(',')) {
                throw invalidQuery();
            }
            statement += ' ORDER BY ' + String.join(ordering, ',');
        }
        Integer rowLimit = cfg.Query_Limit__c == null ? HR_ConfigService.getDefaultQueryLimit() : HR_ConfigService.queryLimit(cfg.Query_Limit__c);
        if (rowLimit > Limits.getLimitQueryRows() - Limits.getQueryRows()) {
            throw invalidQuery();
        }
        try {
            return Database.queryWithBinds(statement + ' LIMIT ' + String.valueOf(rowLimit) + (locking ? ' FOR UPDATE' : ''), bindings, AccessLevel.USER_MODE);
        } catch (QueryException failure) {
            throw invalidQuery();
        }
    }
}