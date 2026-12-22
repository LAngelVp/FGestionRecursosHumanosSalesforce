import { LightningElement } from 'lwc';
import kiosk from '@salesforce/apex/HR_AttendanceService.kiosk';
import kioskBranches from '@salesforce/apex/HR_AttendanceService.kioskBranches';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import locale from '@salesforce/i18n/locale';
import accept from '@salesforce/label/c.HR_ASI_BTN_ACCEPT';
import clear from '@salesforce/label/c.HR_ASI_BTN_CLEAR';
import back from '@salesforce/label/c.HR_ASI_BTN_BACK';
import eventMessage from '@salesforce/label/c.HR_ASI_MSG_EVENT';
import noBranches from '@salesforce/label/c.HR_ASI_MSG_NO_BRANCH';
import {labels,rules,issue,validateContainer,controlProps} from 'c/hrEnterpriseUi';
import guest from '@salesforce/user/isGuest';
import internalKiosk from '@salesforce/customPermission/HR_Run_Kiosk';
import pair from '@salesforce/apex/HR_PublicKioskService.pair';
import punch from '@salesforce/apex/HR_PublicKioskService.punch';
import { pinInputLimit } from './pinInput';
import tokenLabel from '@salesforce/label/c.HR_ASI_LBL_TOKEN';
import pairLabel from '@salesforce/label/c.HR_ASI_BTN_PAIR';
import forgetLabel from '@salesforce/label/c.HR_ASI_BTN_FORGET';
import paired from '@salesforce/label/c.HR_ASI_MSG_PAIRED';
import deviceError from '@salesforce/label/c.HR_ASI_ERR_DEVICE';
const deviceKey='hr.tablet.v1';

export default class HrAttendanceKiosk extends LightningElement {
    controls=controlProps;
    pinInput(event){this.pin=event.target.value;}
    labels = { ...labels, accept, clear, back,tokenLabel,pairLabel,forgetLabel,paired };
    tablet=Boolean(guest||!internalKiosk);bound=false;branchName='';candidate='';
    get enteringToken(){return this.tablet&&!this.bound;}get pairDisabled(){return this.busy||!this.candidate;}
    get showPad(){return !this.enteringToken;}
    tokenInput(event){this.candidate=event.target.value.trim();}
    async activate(){if(this.pairDisabled||!validateContainer(this.template))return;this.busy=true;const deviceToken=this.candidate;this.candidate='';try{const result=await pair({deviceToken});if(result?.ok!==true||!result.branchName)throw Error();localStorage.setItem(deviceKey,deviceToken);this.branchName=result.branchName;this.bound=true;this.notice=paired;}catch{this.notice=deviceError;}finally{this.busy=false;}}
    forget(){try{localStorage.removeItem(deviceKey);}finally{this.bound=false;this.branchName='';this.pin='';this.candidate='';this.notice='';}}
    digits = Array.from('123456789');
    sites = [];
    selected;
    maxLength;
    pin = '';
    busy = false;
    notice = '';
    generation = 0;

    async connectedCallback() { if(!this.tablet){this.loadBranches();return;}const generation=++this.generation;this.busy=true;try{this.maxLength=pinInputLimit;const deviceToken=localStorage.getItem(deviceKey);if(deviceToken){const result=await pair({deviceToken});if(generation!==this.generation)return;if(result?.ok===true&&result.branchName){this.branchName=result.branchName;this.bound=true;}else{this.forget();this.notice=deviceError;}}}catch{this.notice=deviceError;}finally{if(generation===this.generation)this.busy=false;} }
    disconnectedCallback() { this.generation++; this.pin = ''; this.candidate='';this.selected = undefined; }
    async loadBranches() {
        const generation = ++this.generation;
        this.busy = true;
        try {
            let afterId = null;
            const branches = [];
            do {
                const page = await kioskBranches({ afterId });
                if (generation !== this.generation) return;
                branches.push(...page.branches);
                this.maxLength = page.maxLength;
                afterId = page.afterId;
            } while (afterId);
            this.sites = branches.sort((left, right) => left.name.localeCompare(right.name, locale));
            this.notice = branches.length ? '' : noBranches;
        } catch (error) { this.notice = error?.body?.message || labels.HR_ASI_ERR_BRANCH; }
        finally { if (generation === this.generation) this.busy = false; }
    }
    get branches() {
        return this.sites.map(site => ({ ...site, pressed: site.id === this.selected?.id,
            style: 'slds-button slds-badge slds-m-around_xx-small slds-p-horizontal_medium slds-p-vertical_small ' +
                (site.id === this.selected?.id ? 'slds-button_brand' : 'slds-button_neutral') }));
    }
    get disabled() { return this.busy || (this.tablet?!this.bound:!this.selected) || !this.pin; }
    focusPad() { this.template.querySelector('[data-pad]')?.focus(); }
    choose(event) {
        if (this.busy) return;
        this.selected = this.sites.find(site => site.id === event.currentTarget.dataset.id);
        this.pin = ''; this.focusPad();
    }
    append(digit) { if (!this.busy && !this.enteringToken && /^\d$/.test(digit) && this.pin.length < Math.min(this.maxLength,rules.pin.maxLength)) this.pin += digit; }
    press(event) { this.append(event.currentTarget.dataset.digit); this.focusPad(); }
    erase() { if (!this.busy) this.pin = ''; }
    pop() { if (!this.busy) this.pin = this.pin.slice(0, -1); }
    keydown(event) {
        if (this.enteringToken || this.busy || event.ctrlKey || event.metaKey || event.altKey || event.isComposing) return;
        if(event.target.dataset.pad!==undefined){if(event.key==='Enter'){event.preventDefault();this.mark();}return;}
        if (/^[0-9]$/.test(event.key)) { this.append(event.key); this.focusPad(); }
        else if (event.key === 'Backspace') this.pop();
        else if (event.key === 'Escape' || event.key === 'Delete') this.erase();
        else return;
        event.preventDefault();
    }
    toast(message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title: variant === 'success' ? labels.HR_ASI_MSG_SAVED : labels.HR_ASI_HDR_KIOSK, message, variant }));
    }
    async mark() {
        if (this.disabled) return;
        const valid=validateContainer(this.template),invalid=issue(this.pin,rules.pin);if(!valid||invalid){this.notice=invalid||deviceError;this.focusPad();return;}
        const pin = this.pin, site = this.selected, generation = this.generation;
        this.pin = ''; this.busy = true;
        try {
            let coords;
            if (this.tablet || site.gps) {
                try { coords = (await new Promise((resolve, reject) => navigator.geolocation.getCurrentPosition(resolve, reject, { enableHighAccuracy: true, maximumAge: 0 }))).coords; }
                catch { if(!this.tablet){this.toast(labels.HR_ASI_ERR_GEO, 'error'); return;} }
            }
            if (generation !== this.generation) return;
            if(this.tablet){const result=await punch({deviceToken:localStorage.getItem(deviceKey),pin,lat:coords?.latitude??null,lon:coords?.longitude??null});if(generation!==this.generation)return;this.notice=result.ok?eventMessage.replace(/\{([012])\}/g,(_,index)=>[result.employeeName,result.eventLabel,result.timeLabel][index]):result.error||deviceError;this.toast(this.notice,result.ok?'success':'error');return;}
            const result = await kiosk({ pin, branchId: site.id, latitude: coords?.latitude ?? null, longitude: coords?.longitude ?? null });
            if (generation !== this.generation) return;
            if (result.error) { this.toast(result.error, 'error'); return; }
            const time = new Intl.DateTimeFormat(locale, { hour: '2-digit', minute: '2-digit', timeZone: result.zone }).format(new Date(result.at));
            this.toast(eventMessage.replace(/\{([012])\}/g, (_, index) => [result.name, result.event, time][index]), 'success');
        } catch (error) { this.toast(this.tablet?deviceError:(error?.body?.message || labels.HR_ASI_ERR_MARK), 'error'); }
        finally { if (generation === this.generation) { this.pin = ''; this.busy = false; this.focusPad(); } }
    }
}