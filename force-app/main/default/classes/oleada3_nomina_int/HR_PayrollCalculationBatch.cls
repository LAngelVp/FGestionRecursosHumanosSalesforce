public with sharing class HR_PayrollCalculationBatch implements Database.Batchable<SObject>, Database.Stateful {
    private Id periodId;
    private Decimal grossTotal=0, taxTotal=0;
    private Boolean failed=false;
    public HR_PayrollCalculationBatch(Id recordId) { periodId=recordId; }
    public Iterable<SObject> start(Database.BatchableContext context) {
        HR_PayrollData.authorize(); HR_Payroll_Period__c period=HR_PayrollData.period(periodId,false);
        try {
            if (period.HR_Status__c != HR_PayrollData.text('PayRunning') || period.HR_Job_Id__c != String.valueOf(context.getJobId())) { throw HR_Exception.invalidConfig(); }
            return HR_PayrollData.window('PayrollStaff',new Map<String,Object>{'endDate'=>period.HR_End_Date__c});
        } catch (Exception failure) { failed=true; return new List<SObject>(); }
    }
    public void execute(Database.BatchableContext context,List<SObject> scope) {
        HR_PayrollData.authorize(); HR_Payroll_Period__c period=HR_PayrollData.period(periodId,false);
        Map<Id,Set<Date>> days=new Map<Id,Set<Date>>(); Map<Id,HR_Employee__c> staff=new Map<Id,HR_Employee__c>();
        for (SObject item : scope) {
            HR_Employee__c employee=(HR_Employee__c)item;
            if (employee.HR_Termination_Date__c != null && employee.HR_Termination_Date__c < period.HR_Start_Date__c) { continue; }
            if (employee.HR_Current_Salary__c == null || employee.HR_Current_Salary__c < 0) { throw HR_Exception.invalidConfig(); }
            days.put(employee.Id,new Set<Date>()); staff.put(employee.Id,employee);
        }
        Set<Id> siteIds=new Set<Id>();for(HR_Employee__c person:staff.values()){if(person.HR_Branch__c!=null){siteIds.add(person.HR_Branch__c);}}Map<Id,String> sites=HR_PolicyService.sites(siteIds);for(Id person:new Set<Id>(staff.keySet())){if(HR_PolicyService.country(sites.get(staff.get(person).HR_Branch__c))!=HR_PolicyService.country(period.HR_Country_Code__c)){staff.remove(person);days.remove(person);}}
        if (staff.isEmpty()) { return; }
        Map<String,Object> bindings=new Map<String,Object>{'ids'=>staff.keySet(),'startDate'=>period.HR_Start_Date__c,'endDate'=>period.HR_End_Date__c,
            'stage'=>HR_PayrollData.text('ApprovedStage'),'kind'=>HR_PayrollData.text('VacationKind')};
        List<SObject> marks=HR_DynamicSelector.lockRows('F8PayrollMarks',bindings);if(marks.size()>=HR_Query_Config__mdt.getInstance('F8PayrollMarks').Query_Limit__c){throw HR_Exception.invalidConfig();}
        Map<Id,Set<Date>> absences=new Map<Id,Set<Date>>(),tardies=new Map<Id,Set<Date>>();for(Id person:staff.keySet()){absences.put(person,new Set<Date>());tardies.put(person,new Set<Date>());}
        for (SObject item : marks) {
            HR_Attendance_Log__c mark=(HR_Attendance_Log__c)item;
            HR_Employee__c owner=staff.get(mark.HR_Employee__c);if(mark.HR_Date__c<owner.HR_Hire_Date__c || (owner.HR_Termination_Date__c!=null && mark.HR_Date__c>owner.HR_Termination_Date__c)){continue;}
            if(mark.HR_Status__c==HR_PolicyService.token('absent')){absences.get(owner.Id).add(mark.HR_Date__c);}else if(mark.HR_Status__c==HR_PolicyService.token('late')){tardies.get(owner.Id).add(mark.HR_Date__c);}
            if (mark.HR_Check_Out__c != null) { days.get(mark.HR_Employee__c).add(mark.HR_Date__c); }
        }
        List<SObject> leaves=HR_PayrollData.window('PayrollLeaves',bindings);
        for (SObject item : leaves) {
            HR_Leave_Request__c leave=(HR_Leave_Request__c)item;
            Date first=leave.HR_Start_Date__c < period.HR_Start_Date__c ? period.HR_Start_Date__c : leave.HR_Start_Date__c;
            Date last=leave.HR_End_Date__c > period.HR_End_Date__c ? period.HR_End_Date__c : leave.HR_End_Date__c;
            for (Date day=first;day<=last;day=day.addDays(1)) { days.get(leave.HR_Employee__c).add(day);absences.get(leave.HR_Employee__c).remove(day);tardies.get(leave.HR_Employee__c).remove(day); }
        }
        Map<Id,Decimal> bases=new Map<Id,Decimal>(); Integer divisor=HR_PayrollData.amount('MonthlyDivisor');
        for (Id employee : staff.keySet()) {
            Set<Date> validDays=new Set<Date>(); HR_Employee__c person=staff.get(employee);
            for (Date day : days.get(employee)) { if (day>=person.HR_Hire_Date__c && (person.HR_Termination_Date__c==null || day<=person.HR_Termination_Date__c)) { validDays.add(day); } }
            days.put(employee,validDays); bases.put(employee,person.HR_Current_Salary__c * validDays.size() / divisor);
        }
        Map<Id,Decimal> penalties=new Map<Id,Decimal>();HR_Policy_Config__c policy=HR_PolicyService.policy('PolicyPay',period.HR_Country_Code__c);
        for(Id person:staff.keySet()){tardies.get(person).removeAll(absences.get(person));penalties.put(person,HR_PracticeCalculator.penalty(policy,staff.get(person).HR_Current_Salary__c/divisor,absences.get(person).size(),tardies.get(person).size()));}
        HR_CommercialPayroll commercial=new HR_CommercialPayroll();commercial.calculate(period,staff,bases,marks,divisor);Map<String,Object> run=new Map<String,Object>{'period'=>period,'bases'=>bases,'penalties'=>penalties,'overtime'=>commercial.overtime}; HR_RuntimeDispatcher.dispatch('PAYROLL.CALCULATE',run);
        Map<Id,List<HR_Payroll_Line__c>> lines=(Map<Id,List<HR_Payroll_Line__c>>)run.get('lines');
        if (lines==null || lines.keySet()!=staff.keySet()) { throw HR_Exception.invalidConfig(); }
        commercial.append(lines);
        List<HR_Payroll_Receipt__c> receipts=new List<HR_Payroll_Receipt__c>(); String status=HR_PayrollData.text('PayPending');
        String perception=HR_PayrollData.text('PayPerception'), deduction=HR_PayrollData.text('PayDeduction');
        for (Id employee : staff.keySet()) {
            Decimal gross=0,tax=0;
            for (HR_Payroll_Line__c line : lines.get(employee)) {
                if (line.HR_Line_Type__c==perception) { gross+=line.HR_Total_Amount__c; }
                else if (line.HR_Line_Type__c==deduction) { tax+=line.HR_Total_Amount__c; } else { throw HR_Exception.invalidConfig(); }
            }
            receipts.add(new HR_Payroll_Receipt__c(HR_Key__c=HR_Operations.key(periodId,employee),HR_Payroll_Period__c=periodId,HR_Employee__c=employee,HR_Department__c=staff.get(employee).HR_Department__c,
                HR_Worked_Days__c=days.get(employee).size(),HR_Total_Perceptions__c=gross,HR_Total_Deductions__c=tax,HR_Net_Pay__c=gross-tax,HR_Stamp_Status__c=status));
            grossTotal+=gross; taxTotal+=tax;
        }
        HR_PayrollData.write(receipts,true); List<HR_Payroll_Line__c> detail=new List<HR_Payroll_Line__c>();
        for (HR_Payroll_Receipt__c receipt : receipts) {
            for (HR_Payroll_Line__c line : lines.get(receipt.HR_Employee__c)) { line.HR_Payroll_Receipt__c=receipt.Id; detail.add(line); }
        }
        HR_PayrollData.write(detail,true);commercial.persist();
    }
    public void finish(Database.BatchableContext context) {
        List<SObject> jobs=HR_DynamicSelector.executeQuery('PayrollJob',new Map<String,Object>{'jobId'=>context.getJobId()});
        Boolean ok=!failed && !jobs.isEmpty() && ((AsyncApexJob)jobs[0]).NumberOfErrors==0;
        HR_Payroll_Period__c change=new HR_Payroll_Period__c(Id=periodId,HR_Status__c=HR_PayrollData.text(ok?'PayCalculated':'PayFailed'),
            HR_Total_Gross__c=ok?grossTotal:null, HR_Total_Deductions__c=ok?taxTotal:null, HR_Total_Net__c=ok?grossTotal-taxTotal:null);
        HR_PayrollData.write(new List<SObject>{change},false); HR_PayrollData.evidence(change,'PayRunAction');
        if (ok) { Database.executeBatch(new HR_ReceiptPdfBatch(periodId),HR_PayrollData.amount('PdfBatch')); }
    }
}