import { LightningElement, api, track, wire } from 'lwc';
import listObjectives from '@salesforce/apex/OKRController.listObjectives';

// LMS
import { publish, MessageContext } from 'lightning/messageService';
import OKR_REFRESH from '@salesforce/messageChannel/OkrRefresh__c';

export default class OkrNewRelatedRecord extends LightningElement {
  @api objectApiName;     // e.g., 'Task', 'Survey__c'
  @api keyResultId;       // optional (caller may pass null)
  @api objectiveId;       // optional (so we can prefilter KRs list)

  @track krOptions = [];
  labelForObject = 'record';

  @wire(MessageContext) messageContext;

  connectedCallback() {
    this.labelForObject = this.getLabel(this.objectApiName);
    this.loadKrs();
  }

  async loadKrs() {
    try {
      const objs = await listObjectives({ userId: null, year: null });
      const opts = [];
      (objs || []).forEach(o => {
        (o.keyResults || []).forEach(kr => {
          if (!this.objectiveId || this.objectiveId === o.id) {
            opts.push({ label: `${o.name} • ${kr.name}`, value: kr.id });
          }
        });
      });
      this.krOptions = opts;
      if (!this.keyResultId && this.krOptions.length) {
        this.keyResultId = this.krOptions[0].value;
      }
    } catch (e) {
      this.krOptions = [];
    }
  }

  // helpers for template
  get isTask(){ return this.objectApiName === 'Task'; }
  get isEvent(){ return this.objectApiName === 'Event'; }
  get isOpportunity(){ return this.objectApiName === 'Opportunity'; }
  get isContract(){ return this.objectApiName === 'Contract'; }
  get isLead(){ return this.objectApiName === 'Lead'; }
  get isCustom(){
    return !(this.isTask || this.isEvent || this.isOpportunity || this.isContract || this.isLead);
  }

  getLabel(obj){
    const map = {
      Task: 'Call',
      Event: 'Event',
      Opportunity: 'Opportunity',
      Contract: 'Contract',
      Lead: 'Lead',
      Survey__c: 'Survey',
      Review__c: 'Review',
      Google_Review__c: 'Google review',
      Case_Study__c: 'Case study'
    };
    return map[obj] || 'record';
  }

  handleKrPick(e){ this.keyResultId = e.detail.value; }

  // Call this from your template's lightning-record-form onsuccess, or wherever you complete creation
  handleSuccess(){
    this.dispatchEvent(new CustomEvent('okrchange', { bubbles:true, composed:true }));
    this.dispatchEvent(new CustomEvent('close'));
  }

  close(){
    this.dispatchEvent(new CustomEvent('close', { bubbles: true, composed: true }));
  }
}

console.log('[LMS] publish OkrRefresh');
publish(this.messageContext, OKR_REFRESH, { scope: 'OKR' });