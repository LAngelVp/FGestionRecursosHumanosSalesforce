import { LightningElement, api } from 'lwc';
import cell from './cell.html';
export default class HrAvatarTypes extends LightningElement {
    @api getDataTypes(){return {employeeAvatar:{template:cell,standardCellLayout:true,typeAttributes:['src','name']},hrStatus:{template:cell,standardCellLayout:true,typeAttributes:['badge','status']}};}
}