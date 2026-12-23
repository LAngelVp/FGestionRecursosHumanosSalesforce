public without sharing class HR_PolicyAckSharingService implements HR_ITriggerHandler {
    private static final String CAUSE=String.valueOf(Schema.HR_Employee_Policy_Ack__Share.RowCause.HR_Policy_Ack_Team__c);
    private static Map<String,Id> principals=new Map<String,Id>();
    private static final List<Schema.SObjectField> STAFF_FIELDS=new List<Schema.SObjectField>{HR_Employee__c.Id,HR_Employee__c.HR_Manager__c,HR_Employee__c.HR_User__c};

    private static HR_Exception invalid(){return new HR_Exception(System.Label.HR_CORE_ERR_ACCESS);}
    private static Id principal(Boolean owner){
        String key=owner?'owner':'readers';if(!principals.containsKey(key)){
            Map<String,Object> settings=HR_PolicyService.settings('AckPrincipals');String name=(String)settings.get(key);
            List<SObject> found=HR_DynamicSelector.executeQuery('HiringQueues',new Map<String,Object>{'names'=>new Set<String>{name},'kind'=>settings.get(owner?'queueType':'groupType')});
            if(found.size()!=1){throw invalid();}principals.put(key,found[0].Id);
        }return principals.get(key);
    }
    public void handle(System.TriggerOperation operation,List<SObject> newRows,List<SObject> oldRows){execute(null);}
    public void execute(Map<String,Object> context){
        if(!Trigger.isExecuting || Trigger.new==null || Trigger.new.isEmpty()){throw invalid();}
        if(Trigger.new[0] instanceof HR_Employee_Policy_Ack__c){
            if(Trigger.isInsert && Trigger.isBefore){Id owner=principal(true);for(SObject item:Trigger.new){((HR_Employee_Policy_Ack__c)item).OwnerId=owner;}return;}
            if(Trigger.isInsert && Trigger.isAfter){Map<Id,Id> receipts=new Map<Id,Id>();for(SObject item:Trigger.new){receipts.put(item.Id,((HR_Employee_Policy_Ack__c)item).HR_Employee__c);}refresh(receipts,false);return;}
        }else if(Trigger.new[0] instanceof HR_Employee__c && Trigger.isAfter && Trigger.isUpdate){
            Set<Id> changed=new Set<Id>();for(SObject item:Trigger.new){HR_Employee__c current=(HR_Employee__c)item,prior=(HR_Employee__c)Trigger.oldMap.get(item.Id);
                if(current.HR_Manager__c!=prior.HR_Manager__c || current.HR_User__c!=prior.HR_User__c){changed.add(current.Id);}}
            if(!changed.isEmpty()){refresh(affected(changed),true);}return;
        }throw invalid();
    }

    private static List<SObject> window(String plan,Schema.SObjectType objectType,List<Schema.SObjectField> columns,Schema.SObjectField filter,Set<Id> ids,Boolean lockRows){
        if(ids.isEmpty()){return new List<SObject>();}
        HR_Query_Config__mdt cfg=HR_Query_Config__mdt.getInstance(plan);List<String> local=new List<String>(),qualified=new List<String>();
        for(Schema.SObjectField column:columns){local.add(column.getDescribe().getLocalName());qualified.add(column.getDescribe().getName());}
        Boolean shares=objectType==HR_Employee_Policy_Ack__Share.SObjectType;
        String criteria=filter.getDescribe().getLocalName()+' IN :ids'+(shares?' AND RowCause = :reason':'');
        if(cfg==null || !cfg.Is_Active__c || cfg.Object_API_Name__c!=objectType.getDescribe().getLocalName() || cfg.Fields_CSV__c!=String.join(local,',') || cfg.Where_Clause__c!=criteria || String.isNotBlank(cfg.Optional_Filters__c) || String.isNotBlank(cfg.Order_By__c)){throw invalid();}
        Integer ceiling=Math.min(HR_ConfigService.queryLimit(cfg.Query_Limit__c),Limits.getLimitQueryRows()-Limits.getQueryRows());if(ceiling<2){throw invalid();}
        String statement='SELECT '+String.join(qualified,',')+' FROM '+objectType.getDescribe().getName()+' WHERE '+filter.getDescribe().getName()+' IN :ids'+(shares?' AND RowCause = :reason':'')+' LIMIT :ceiling'+(lockRows?' FOR UPDATE':'');
        List<SObject> rows=Database.queryWithBinds(statement,new Map<String,Object>{'ids'=>ids,'reason'=>CAUSE,'ceiling'=>ceiling},AccessLevel.SYSTEM_MODE);
        if(rows.size()>=ceiling){throw invalid();}return rows;
    }
    private static Map<Id,Id> affected(Set<Id> roots){
        Set<Id> frontier=roots.clone(),staff=roots.clone();Integer depth=0,maximum=HR_PayrollData.amount('MaxHierarchyDepth');
        while(!frontier.isEmpty()){
            Set<Id> children=new Map<Id,SObject>(window('AckChildren',HR_Employee__c.SObjectType,STAFF_FIELDS,HR_Employee__c.HR_Manager__c,frontier,true)).keySet().clone();
            children.removeAll(staff);if(!children.isEmpty() && ++depth>maximum){throw invalid();}staff.addAll(children);frontier=children;
        }
        Map<Id,Id> result=new Map<Id,Id>();for(SObject item:window('AckAffected',HR_Employee_Policy_Ack__c.SObjectType,new List<Schema.SObjectField>{HR_Employee_Policy_Ack__c.Id,HR_Employee_Policy_Ack__c.HR_Employee__c},HR_Employee_Policy_Ack__c.HR_Employee__c,staff,true)){result.put(item.Id,((HR_Employee_Policy_Ack__c)item).HR_Employee__c);}return result;
    }
    private static void refresh(Map<Id,Id> receipts,Boolean existing){
        if(receipts.isEmpty()){return;}
        Set<Id> employees=new Set<Id>(receipts.values()),frontier=employees.clone(),users=new Set<Id>();Map<Id,HR_Employee__c> graph=new Map<Id,HR_Employee__c>();
        Integer depth=0,maximum=HR_PayrollData.amount('MaxHierarchyDepth');
        while(!frontier.isEmpty()){
            if(depth++>maximum){throw invalid();}List<SObject> found=window('AckAncestors',HR_Employee__c.SObjectType,STAFF_FIELDS,HR_Employee__c.Id,frontier,true);
            if(found.size()!=frontier.size()){throw invalid();}frontier=new Set<Id>();
            for(SObject item:found){HR_Employee__c person=(HR_Employee__c)item;graph.put(person.Id,person);if(person.HR_User__c!=null){users.add(person.HR_User__c);}if(person.HR_Manager__c!=null){frontier.add(person.HR_Manager__c);}}frontier.removeAll(graph.keySet());
        }
        Set<Id> active=new Set<Id>();for(SObject item:window('AckActiveUsers',User.SObjectType,new List<Schema.SObjectField>{User.Id,User.IsActive},User.Id,users,false)){if(((User)item).IsActive){active.add(item.Id);}}
        Id admins=principal(false);Map<Id,Set<Id>> teams=new Map<Id,Set<Id>>();
        for(Id employee:employees){Id current=employee;Set<Id> visited=new Set<Id>(),readers=new Set<Id>{admins};
            while(current!=null){if(!visited.add(current) || visited.size()>maximum+1){throw invalid();}HR_Employee__c person=graph.get(current);if(person==null){throw invalid();}if(active.contains(person.HR_User__c)){readers.add(person.HR_User__c);}current=person.HR_Manager__c;}teams.put(employee,readers);}
        Map<Id,Set<Id>> pending=new Map<Id,Set<Id>>();for(Id receipt:receipts.keySet()){pending.put(receipt,teams.get(receipts.get(receipt)).clone());}
        List<SObject> revoke=new List<SObject>();if(existing){for(SObject item:window('AckGrants',HR_Employee_Policy_Ack__Share.SObjectType,new List<Schema.SObjectField>{HR_Employee_Policy_Ack__Share.Id,HR_Employee_Policy_Ack__Share.ParentId,HR_Employee_Policy_Ack__Share.UserOrGroupId,HR_Employee_Policy_Ack__Share.AccessLevel},HR_Employee_Policy_Ack__Share.ParentId,receipts.keySet(),false)){
            HR_Employee_Policy_Ack__Share grant=(HR_Employee_Policy_Ack__Share)item;
            if(grant.AccessLevel!='Read' || !pending.get(grant.ParentId).remove(grant.UserOrGroupId)){revoke.add(grant);}
        }}
        List<HR_Employee_Policy_Ack__Share> add=new List<HR_Employee_Policy_Ack__Share>();for(Id receipt:pending.keySet()){for(Id reader:pending.get(receipt)){add.add(new HR_Employee_Policy_Ack__Share(ParentId=receipt,UserOrGroupId=reader,AccessLevel='Read',RowCause=CAUSE));}}
        if(add.size()+revoke.size()>Limits.getLimitDmlRows()-Limits.getDmlRows()){throw invalid();}
        if(!revoke.isEmpty()){Database.delete(revoke,true,AccessLevel.SYSTEM_MODE);}if(!add.isEmpty()){Database.insert(add,true,AccessLevel.SYSTEM_MODE);}
    }
}