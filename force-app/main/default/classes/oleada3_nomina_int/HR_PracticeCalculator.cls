public with sharing class HR_PracticeCalculator implements HR_IPayrollCalculator {
    public static Decimal penalty(HR_Policy_Config__c policy,Decimal daily,Integer absences,Integer tardies){
        Integer count=absences+tardies/policy.HR_Tardies_Per_Absence__c.intValue();Decimal unit=policy.HR_Absence_Penalty_Type__c==HR_PolicyService.token('fixed')?policy.HR_Absence_Penalty_Value__c:daily*policy.HR_Absence_Penalty_Value__c/100;
        return (count*unit).setScale(2,RoundingMode.HALF_UP);
    }
    public Decimal calculate(Decimal taxableBase, HR_Payroll_Rule__mdt rule) {
        if (taxableBase == null || taxableBase < 0 || rule.Fixed_Fee__c == null || rule.Rate_Percent__c == null) { throw HR_Exception.invalidConfig(); }
        return (rule.Fixed_Fee__c + (taxableBase - rule.Lower_Limit__c) * rule.Rate_Percent__c / 100).setScale(2,RoundingMode.HALF_UP);
    }
    private HR_Payroll_Rule__mdt selectRule(List<HR_Payroll_Rule__mdt> rules, String kind, Decimal baseAmount) {
        HR_Payroll_Rule__mdt selected;
        for (HR_Payroll_Rule__mdt rule : rules) {
            if (rule.Rule_Type__c == kind && rule.Lower_Limit__c <= baseAmount && rule.Upper_Limit__c >= baseAmount) {
                if (selected != null) { throw HR_Exception.invalidConfig(); } selected = rule;
            }
        }
        if (selected == null) { throw HR_Exception.invalidConfig(); } return selected;
    }
    public void execute(Map<String,Object> context) {
        HR_Payroll_Period__c period = (HR_Payroll_Period__c) context.get('period');
        Map<Id,Decimal> bases = (Map<Id,Decimal>) context.get('bases'); Map<Id,List<HR_Payroll_Line__c>> output = new Map<Id,List<HR_Payroll_Line__c>>();
        List<HR_Payroll_Rule__mdt> rules = new List<HR_Payroll_Rule__mdt>();
        for (HR_Payroll_Rule__mdt rule : HR_Payroll_Rule__mdt.getAll().values()) {
            if (rule.Is_Active__c && rule.Country_Code__c == period.HR_Country_Code__c && rule.Fiscal_Year__c == period.HR_End_Date__c.year()) { rules.add(rule); }
        }
        String grossKind=HR_PayrollData.text('GrossRule'), taxKind=HR_PayrollData.text('TaxRule');
        String grossLine=HR_PayrollData.text('PayPerception'), taxLine=HR_PayrollData.text('PayDeduction');
        for (Id employee : bases.keySet()) {
            Decimal baseAmount=bases.get(employee); HR_Payroll_Rule__mdt perception=selectRule(rules,grossKind,baseAmount);
            Decimal gross=(baseAmount + calculate(baseAmount,perception)).setScale(2,RoundingMode.HALF_UP);
            Map<Id,Decimal> overtime=(Map<Id,Decimal>)context.get('overtime');Decimal extra=overtime==null?0:overtime.get(employee);HR_Payroll_Rule__mdt deduction=selectRule(rules,taxKind,gross+extra); Decimal tax=calculate(gross+extra,deduction);
            if (tax < 0 || tax > gross+extra) { throw HR_Exception.invalidConfig(); }
            output.put(employee,new List<HR_Payroll_Line__c>{
                new HR_Payroll_Line__c(HR_Concept_Code__c=perception.Concept_Code__c,HR_Concept_Name__c=perception.MasterLabel,HR_Line_Type__c=grossLine,HR_Taxable_Amount__c=gross,HR_Exempt_Amount__c=0,HR_Total_Amount__c=gross),
                new HR_Payroll_Line__c(HR_Concept_Code__c=deduction.Concept_Code__c,HR_Concept_Name__c=deduction.MasterLabel,HR_Line_Type__c=taxLine,HR_Taxable_Amount__c=0,HR_Exempt_Amount__c=0,HR_Total_Amount__c=tax)});
            Map<Id,Decimal> penalties=(Map<Id,Decimal>)context.get('penalties');if(penalties!=null && penalties.get(employee)>0){output.get(employee).add(new HR_Payroll_Line__c(HR_Concept_Code__c=HR_PolicyService.token('concept'),HR_Concept_Name__c=System.Label.HR_NOM_LBL_PENALTY,HR_Line_Type__c=taxLine,HR_Taxable_Amount__c=0,HR_Exempt_Amount__c=0,HR_Total_Amount__c=penalties.get(employee)));}
            if(extra>0){output.get(employee).add(new HR_Payroll_Line__c(HR_Concept_Code__c=HR_CommercialAttendance.rule('extraCode'),HR_Concept_Name__c=System.Label.HR_NOM_LBL_OVERTIME,HR_Line_Type__c=grossLine,HR_Taxable_Amount__c=extra,HR_Exempt_Amount__c=0,HR_Total_Amount__c=extra));}
        }
        context.put('lines',output);
    }
}