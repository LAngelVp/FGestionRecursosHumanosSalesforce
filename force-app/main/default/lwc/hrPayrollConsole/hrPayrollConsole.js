import { LightningElement, wire } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import { refreshApex } from '@salesforce/apex';
import sheetjs from '@salesforce/resourceUrl/SheetJS';
import calculate from '@salesforce/apex/HR_PayrollConsoleController.start';
import status from '@salesforce/apex/HR_PayrollConsoleController.status';
import receipts from '@salesforce/apex/HR_PayrollConsoleController.receipts';
import period from '@salesforce/schema/HR_Payroll_Period__c';
import grossField from '@salesforce/schema/HR_Payroll_Receipt__c.HR_Total_Perceptions__c';
import deductionsField from '@salesforce/schema/HR_Payroll_Receipt__c.HR_Total_Deductions__c';
import netField from '@salesforce/schema/HR_Payroll_Receipt__c.HR_Net_Pay__c';
import title from '@salesforce/label/c.HR_NOM_HDR_CONSOLE';
import periodLabel from '@salesforce/label/c.HR_NOM_LBL_PERIOD';
import gross from '@salesforce/label/c.HR_NOM_LBL_GROSS';
import deductions from '@salesforce/label/c.HR_NOM_LBL_DEDUCTIONS';
import net from '@salesforce/label/c.HR_NOM_LBL_NET';
import number from '@salesforce/label/c.HR_EMP_LBL_NUMBER';
import startLabel from '@salesforce/label/c.HR_NOM_BTN_CALCULATE';
import exportLabel from '@salesforce/label/c.HR_NOM_BTN_EXPORT';
import refresh from '@salesforce/label/c.HR_NOM_BTN_REFRESH';
import started from '@salesforce/label/c.HR_NOM_MSG_STARTED';
import error from '@salesforce/label/c.HR_NOM_ERR_RUN';

export default class HrPayrollConsole extends LightningElement {
    labels = { title, periodLabel, startLabel, exportLabel, refresh, error };
    objectName = period.objectApiName; periodId; busy = false; message = ''; library;
    rows = []; columns = [{ label: number, fieldName: 'Name' }, { label: gross, fieldName: grossField.fieldApiName, type: 'currency' },
        { label: deductions, fieldName: deductionsField.fieldApiName, type: 'currency' }, { label: net, fieldName: netField.fieldApiName, type: 'currency' }];
    @wire(status, { periodId: '$periodId' }) state;
    get disabled() { return this.busy || !this.periodId; }
    get hasRows() { return this.rows.length > 0; }
    select(event) { this.periodId = event.detail.recordId || undefined; this.rows = []; this.message = ''; }
    async command(event) {
        if (this.disabled) return;
        const action = event.currentTarget.name;
        this.busy = true; this.message = '';
        try {
            if (action === 'calculate') { await calculate({ periodId: this.periodId }); this.message = started; }
            await refreshApex(this.state);
            if (action === 'export') {
                this.rows = await receipts({ periodId: this.periodId });
                if (!this.library) this.library = loadScript(this, sheetjs + '/xlsx.full.min.js');
                await this.library;
                const excel = window.XLSX, book = excel.utils.book_new();
                const rows = [this.columns.map(column => column.label), ...this.rows.map(row => this.columns.map(column => row[column.fieldName]))];
                excel.utils.book_append_sheet(book, excel.utils.aoa_to_sheet(rows), net);
                excel.writeFile(book, `${title}.xlsx`, { bookType: 'xlsx' });
            }
        } catch { this.message = error; this.library = undefined; } finally { this.busy = false; }
    }
}