import { LightningElement } from 'lwc';
import checkIn from '@salesforce/apex/HR_AttendanceService.checkIn';
import checkOut from '@salesforce/apex/HR_AttendanceService.checkOut';
import title from '@salesforce/label/c.HR_ASI_HDR_CLOCK';
import enter from '@salesforce/label/c.HR_ASI_BTN_IN';
import leave from '@salesforce/label/c.HR_ASI_BTN_OUT';
import location from '@salesforce/label/c.HR_ASI_LBL_LOCATION';
import saved from '@salesforce/label/c.HR_ASI_MSG_SAVED';
import error from '@salesforce/label/c.HR_ASI_ERR_MARK';

export default class HrAttendanceClock extends LightningElement {
    labels = { title, enter, leave, location };
    busy = false;
    useLocation = false;
    message = '';
    toggle(event) { this.useLocation = event.target.checked; }
    async mark(event) {
        if (this.busy) return;
        const entering = event.currentTarget.name === 'in';
        this.busy = true;
        this.message = '';
        try {
            if (entering) {
                const position = this.useLocation ? await new Promise((resolve, reject) => navigator.geolocation.getCurrentPosition(resolve, reject)) : null;
                await checkIn({ latitude: position?.coords.latitude ?? null, longitude: position?.coords.longitude ?? null });
            } else { await checkOut(); }
            this.message = saved;
        } catch { this.message = error; } finally { this.busy = false; }
    }
}