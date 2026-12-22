import {LightningElement,api} from 'lwc';
import searchUsers from '@salesforce/apex/HR_RoleAdminService.searchUsers';
import setRole from '@salesforce/apex/HR_RoleAdminService.setRole';
import commercialUsers from '@salesforce/apex/HR_UserRoleAdminService.searchUsers';
import commercialRole from '@salesforce/apex/HR_UserRoleAdminService.setRole';
import {refreshApex} from '@salesforce/apex';
import {wire} from 'lwc';
import title from '@salesforce/label/c.HR_ORG_HDR_ROLES';
import internal from '@salesforce/label/c.HR_ORG_LBL_INTERNAL_USERS';
import guest from '@salesforce/label/c.HR_ORG_LBL_GUEST_USERS';
import searchLabel from '@salesforce/label/c.HR_ORG_LBL_USER_SEARCH';
import previous from '@salesforce/label/c.HR_ORG_BTN_PREV';
import next from '@salesforce/label/c.HR_ORG_BTN_NEXT';
import empty from '@salesforce/label/c.HR_ORG_MSG_EMPTY_PAGE';
import changed from '@salesforce/label/c.HR_ORG_MSG_ROLE';
import same from '@salesforce/label/c.HR_ORG_MSG_UNCHANGED';
import denied from '@salesforce/label/c.HR_ORG_ERR_ROLE';
import guestRole from '@salesforce/label/c.HR_ORG_LBL_GUEST_ROLE';
import {controlProps,validateContainer} from 'c/hrEnterpriseUi';

export default class HrRoleAdmin extends LightningElement {
    controls=controlProps;
    @api optional=false;
    labels={title,searchLabel,previous,next,empty};types=[{label:internal,value:'internal'},{label:guest,value:'guest'}];
    mode='internal';search='';cursor=null;trail=[];selected=null;saving=false;message='';failure='';
    get guests(){return this.mode==='guest';}
    get optionalSearch(){return this.optional?this.search:undefined;}get coreSearch(){return this.optional?undefined:this.search;}
    @wire(searchUsers,{search:'$optionalSearch',afterId:'$cursor',guests:'$guests'}) optionalPage;
    @wire(commercialUsers,{search:'$coreSearch',afterId:'$cursor'}) corePage;
    get page(){return (this.optional?this.optionalPage:this.corePage)||{};}
    get choices(){return (this.page.data?.users||[]).map(person=>({label:[person.name,person.email].filter(Boolean).join(' · '),value:person.id}));}
    get people(){return this.choices.length>0;}
    get person(){return this.page.data?.users.find(item=>item.id===this.selected);}
    get roles(){return (this.page.data?.roles||[]).map(role=>({...role,label:this.guests?guestRole:role.label,assigned:this.person?.roles.includes(role.key),disabled:this.saving||(this.person?.self&&role.key==='admin'&&this.person?.roles.includes(role.key))}));}
    get noPrev(){return this.saving||!this.trail.length;}get noNext(){return this.saving||!this.page.data?.afterId;}
    get fault(){return this.failure||(this.page.error?denied:'');}
    reset(){this.selected=null;this.cursor=null;this.trail=[];this.failure='';this.message='';}
    switchMode(event){if(!validateContainer(event.currentTarget))return;this.reset();this.mode=event.detail.value;}
    filter(event){if(!validateContainer(event.currentTarget))return;this.reset();this.search=event.target.value?.trim()||'';}
    selectUser(event){if(!validateContainer(event.currentTarget))return;this.selected=event.detail.value;this.failure='';this.message='';}
    navigate(event){if(this.saving)return;this.selected=null;this.message='';this.failure='';if(event.currentTarget.name==='next'){if(!this.page.data?.afterId)return;this.trail=[...this.trail,this.cursor];this.cursor=this.page.data.afterId;}else if(this.trail.length){this.cursor=this.trail[this.trail.length-1];this.trail=this.trail.slice(0,-1);}}
    async toggle(event){if(this.saving||!this.person||!validateContainer(this.template))return;const input=event.target,roleKey=input.name,enabled=input.checked,person=this.person;this.saving=true;this.failure='';this.message='';try{const change=this.optional?setRole:commercialRole;const updated=await change({userId:person.id,roleKey,enabled});await refreshApex(this.page);this.message=updated?changed:same;if(updated)this.dispatchEvent(new CustomEvent('healthchange'));}catch(failure){input.checked=person.roles.includes(roleKey);this.failure=failure?.body?.message||denied;}finally{this.saving=false;}}
}