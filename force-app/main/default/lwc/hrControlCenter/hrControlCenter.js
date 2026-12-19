import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import health from '@salesforce/apex/HR_ControlCenterService.getSystemHealth';
import initialize from '@salesforce/apex/HR_ControlCenterService.initializeWorkspace';
import setAutomation from '@salesforce/apex/HR_ControlCenterService.setAutomation';
import heading from '@salesforce/label/c.HR_ORG_HDR_HEALTH';
import init from '@salesforce/label/c.HR_ORG_BTN_INITIALIZE';
import initialized from '@salesforce/label/c.HR_ORG_MSG_READY';
import unchanged from '@salesforce/label/c.HR_ORG_MSG_UNCHANGED';
import refresh from '@salesforce/label/c.HR_NOM_BTN_REFRESH';
import ok from '@salesforce/label/c.HR_ORG_LBL_OK';
import warning from '@salesforce/label/c.HR_ORG_LBL_WARNING';
import pending from '@salesforce/label/c.HR_ORG_LBL_PENDING';
import active from '@salesforce/label/c.HR_ORG_LBL_ENABLED';
import paused from '@salesforce/label/c.HR_ORG_LBL_PAUSED';
import cron from '@salesforce/label/c.HR_ORG_LBL_CRON';
import effective from '@salesforce/label/c.HR_ORG_LBL_EFFECTIVE_CRON';
import next from '@salesforce/label/c.HR_ORG_LBL_NEXT';
import noDate from '@salesforce/label/c.HR_ORG_LBL_NO_DATE';
import enable from '@salesforce/label/c.HR_ORG_BTN_ENABLE';
import pause from '@salesforce/label/c.HR_ORG_BTN_PAUSE';
import guide from '@salesforce/label/c.HR_ORG_HDR_GUEST_GUIDE';
import stepOne from '@salesforce/label/c.HR_ORG_MSG_GUEST_ONE';
import stepTwo from '@salesforce/label/c.HR_ORG_MSG_GUEST_TWO';
import stepThree from '@salesforce/label/c.HR_ORG_MSG_GUEST_THREE';
import error from '@salesforce/label/c.HR_ORG_ERR_CENTER';
import saved from '@salesforce/label/c.HR_GEN_MSG_SAVED';

const states = {
    ok: { text:ok, style:'slds-badge slds-theme_success', icon:'utility:success' },
    warning: { text:warning, style:'slds-badge slds-theme_warning', icon:'utility:warning' },
    pending: { text:pending, style:'slds-badge', icon:'utility:clock' }
};
export default class HrControlCenter extends LightningElement {
    labels = { heading, init, refresh, cron, effective, next, noDate, guide, stepOne, stepTwo, stepThree };
    busy=false; message=''; failure='';
    @wire(health) model;
    get pillars(){return (this.model.data?.pillars||[]).map(item=>({...item,...(states[item.state]||states.warning)}));}
    get jobs(){return (this.model.data?.jobs||[]).map(job=>({...job,status:job.ambiguous?warning:job.active?active:paused,action:job.active?pause:enable,icon:job.active?'utility:pause':'utility:play',drift:job.effectiveCron&&job.effectiveCron!==job.cron,disabled:this.busy||job.ambiguous}));}
    get showGuide(){return this.pillars.some(item=>item.key==='guest'&&item.state!=='ok');}
    get fault(){return this.failure||(this.model.error?error:'');}
    @api refreshHealth(){return this.model?.data||this.model?.error?refreshApex(this.model):Promise.resolve();}
    async command(event){
        if(this.busy)return;this.busy=true;this.failure='';this.message='';const action=event.currentTarget.name;
        try{
            if(action==='initialize'){const changed=await initialize();this.message=changed?initialized:unchanged;this.dispatchEvent(new CustomEvent('initialized'));}
            else if(action!=='refresh'){const job=this.jobs.find(item=>item.key===action);if(!job||job.ambiguous)return;const changed=await setAutomation({processKey:job.key,enabled:!job.active});this.message=changed?saved:unchanged;}
            await this.refreshHealth();
        }catch(failure){this.failure=failure?.body?.message||error;}finally{this.busy=false;}
    }
}