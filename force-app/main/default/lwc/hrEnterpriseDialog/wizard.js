import identity from '@salesforce/label/c.HR_UX_STEP_IDENTITY';
import structure from '@salesforce/label/c.HR_UX_STEP_STRUCTURE';
import compensation from '@salesforce/label/c.HR_UX_STEP_COMPENSATION';
import terms from '@salesforce/label/c.HR_UX_STEP_TERMS';
import details from '@salesforce/label/c.HR_UX_STEP_DETAILS';
import results from '@salesforce/label/c.HR_UX_STEP_RESULTS';
import request from '@salesforce/label/c.HR_UX_STEP_REQUEST';
import pin from '@salesforce/label/c.HR_UX_STEP_PIN';
import policy from '@salesforce/label/c.HR_CORE_LBL_POLICY';

const apiNames = text => text.split(' ').map(key => key === 'Name' ? key : `HR_${key}__c`);
const layouts = {
    HR_Employee__c: [[identity,'Employee_Code First_Name Last_Name Legal_Name Birth_Date Marital_Status Email Personal_Email Phone Address'],[structure,'Branch Department Position Manager Shift User Work_Modality Hire_Date Status Termination_Date Termination_Reason'],[compensation,'Current_Salary Payment_Frequency Bank_Name Bank_Account Tax_ID SSN']],
    HR_Department__c: [[details,'Name Code Description Department_Type Location Is_Active'],[structure,'Branch Parent_Department Manager Cost_Center Annual_Budget']],
    HR_Position__c: [[structure,'Name Code Department Level Is_Active Description Requirements'],[terms,'Min_Salary Max_Salary Work_Modality Employment_Type Headcount_Budget']],
    HR_Contract__c: [[details,'Employee Contract_Type Status Start_Date End_Date Trial_End_Date Signed_Date'],[terms,'Base_Salary Proposed_Salary Work_Schedule_Desc Auto_Renew Notes']],
    HR_Performance_Review__c: [[details,'Employee Cycle_Name Review_Type Period_Start Period_End'],[results,'Self_Score Manager_Score Overall_Score Strengths Areas_Improvement Action_Plan']],
    HR_Training_Course__c: [[details,'Name Category Description Objectives Modality Instructor Provider'],[terms,'Duration_Hours Start_Date End_Date Max_Capacity Status Is_Mandatory']],
    HR_Recurring_Deduction__c: [[details,'Name Employee Type Calc_Mode Value'],[terms,'Start_Date End_Date Remaining_Balance Is_Active']],
    HR_Disciplinary_Action__c: [[details,'Action_Type Incident_Date Description Policy_Clause Witnesses'],[results,'Resolution Status']]
};

export function defaultFields(objectName) {
    return (layouts[objectName] || []).flatMap(([, names]) => apiNames(names));
}

export function stepsFor(objectName, fields, confirmPin = false) {
    const groups = [];
    const remaining = new Set(fields);
    if (fields.length > 6) {
        for (const [label, names] of layouts[objectName] || []) {
            const selected = apiNames(names).filter(name => remaining.delete(name));
            if (selected.length) groups.push({ label, fields: selected });
        }
    }
    if (remaining.size || !groups.length) {
        const rest = [...remaining];
        if (!groups.length && rest.length > 6) groups.push({ label: details, fields: rest.splice(0, Math.ceil(rest.length / 2)) });
        groups.push({ label: confirmPin ? (objectName ? request : policy) : groups.length ? terms : details, fields: rest });
    }
    if (confirmPin) groups.push({ label: pin, fields: [] });
    return groups.map((group, index) => ({ ...group, value: String(index) }));
}