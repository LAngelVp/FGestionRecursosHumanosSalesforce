public with sharing class HR_PeriodGuard implements HR_ITriggerHandler {
    public void execute(Map<String,Object> context) {
        handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));
    }
    public void handle(System.TriggerOperation operation,List<SObject> newRows,List<SObject> oldRows) {
        String closed=HR_ConfigService.getText('PayClosed'); Map<Id,SObject> previous=oldRows==null?new Map<Id,SObject>():new Map<Id,SObject>(oldRows);
        for(SObject row : newRows){HR_Payroll_Period__c period=(HR_Payroll_Period__c)row;HR_Payroll_Period__c oldPeriod=(HR_Payroll_Period__c)previous.get(period.Id);
            if ((oldPeriod!=null && oldPeriod.HR_Status__c==closed) || (period.HR_Status__c==closed && HR_PayrollConsoleController.closing!=true)) {period.addError(System.Label.HR_NOM_ERR_RUN);}
        }
    }
}