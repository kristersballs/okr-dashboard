import { LightningElement, api, track } from 'lwc';
import createKeyResult from '@salesforce/apex/OKRController.createKeyResult';
import listObjectives from '@salesforce/apex/OKRController.listObjectives';

export default class OkrNewKeyResultModal extends LightningElement {
  @api userId;
  @api year;

  @api objectiveId;        // may be pre-set
  @api targetType;         // may be pre-set
  @api objectiveOptions = []; // provided by parent (fresh)

  @track _objectiveOptions = [];
  name = '';
  targetNumber = 1;

  targetTypeOptions = [
    { label:'Calls', value:'Calls' },
    { label:'Events', value:'Events' },
    { label:'Opportunities', value:'Opportunities' },
    { label:'Contracts', value:'Contracts' },
    { label:'Leads_Web', value:'Leads_Web' },
    { label:'Surveys', value:'Surveys' },
    { label:'Reviews', value:'Reviews' },
    { label:'Google_Reviews', value:'Google_Reviews' },
    { label:'Case_Studies', value:'Case_Studies' }
  ];

  connectedCallback(){ this.initOptions(); }

  async initOptions(){
    // Prefer live options from the board; fallback to server if empty
    if (this.objectiveOptions?.length) {
      this._objectiveOptions = this.objectiveOptions;
    } else {
      const rows = await listObjectives({ userId: this.userId, year: this.year });
      this._objectiveOptions = (rows || []).map(r => ({ label:r.label ?? r.Name, value:r.value ?? r.Id }));
    }
    if (!this.objectiveId && this._objectiveOptions.length) this.objectiveId = this._objectiveOptions[0].value;
    if (!this.targetType) this.targetType = 'Calls';
  }

  get objectiveOptionsComputed(){ return this._objectiveOptions; }
  get disabled(){ return !this.objectiveId || !this.name || !this.targetType; }

  handleObjective(e){ this.objectiveId = e.detail.value; }
  handleName(e){ this.name = e.detail.value; }
  handleTargetType(e){ this.targetType = e.detail.value; }
  handleTargetNumber(e){ this.targetNumber = Number(e.detail.value); }

  cancel(){ this.dispatchEvent(new CustomEvent('cancel')); }

  async submit(){
    await createKeyResult({
      objectiveId: this.objectiveId,
      name: (this.name || '').trim(),
      targetType: this.targetType,
      targetNumber: this.targetNumber,
      eventTypeFilter: null,
      contractTypeFilter: null
    });
    this.dispatchEvent(new CustomEvent('okrchange', { bubbles:true, composed:true }));
    this.dispatchEvent(new CustomEvent('success'));
  }
}
