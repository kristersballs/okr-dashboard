import { LightningElement, api, track } from 'lwc';
import createSection from '@salesforce/apex/OKRController.createSection';

export default class OkrNewSectionModal extends LightningElement {
  @api userId;
  @api year;
  @track name = '';
  @api yearOptions = [];

  get disabled(){ return !this.name || !this.name.trim() || !this.userId || !this.year; }
  handleName(e){ this.name = e.detail.value; }
  handleYear(e){ this.year = e.detail.value; }

  cancel(){ this.dispatchEvent(new CustomEvent('cancel')); }

  async submit(){
    const n = (this.name || '').trim();
    await createSection({ name: n, userId: this.userId, year: this.year });
    this.dispatchEvent(new CustomEvent('okrchange', { bubbles:true, composed:true }));
    this.dispatchEvent(new CustomEvent('created'));
  }
}
