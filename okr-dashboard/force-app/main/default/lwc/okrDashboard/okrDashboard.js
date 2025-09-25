import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import USER_ID from '@salesforce/user/Id';

// Apex
import getSectionsWithObjectives from '@salesforce/apex/OKRController.getSectionsWithObjectives';
import listActiveUsers from '@salesforce/apex/OKRController.listActiveUsers';
import listSections from '@salesforce/apex/OKRController.listSections';
import createObjectiveFull from '@salesforce/apex/OKRController.createObjectiveFull';
import updateObjectiveOrder from '@salesforce/apex/OKRController.updateObjectiveOrder';


export default class OkrDashboard extends LightningElement {
  @api year;
  @api userId;

  @track userOptions = [];
  @track sections = [];
  @track yearOptions = [];
  @track lastError;

  // modals
  @track showSectionModal = false;
  @track showKrModal = false;
  @track showObjectiveModal = false;

  // create-objective fields
  objName = '';
  objSectionId;

  // KR presets
  krPresetObjectiveId = null;
  krPresetType = null;

  get disableCreateObjective() {
    return !this.objName || !this.objSectionId;
  }

  // Section picklist for the Objective modal comes from the live board
  get sectionOptionsFromBoard() {
    const opts = [];
    (this.sections || []).forEach(sec => {
      if (sec?.id) opts.push({ label: sec.name, value: sec.id });
    });
    // default selection for convenience
    if (!this.objSectionId && opts.length) this.objSectionId = opts[0].value;
    return opts;
  }

  // ---- decorate wired data
  _wiredResult;
  @wire(getSectionsWithObjectives, { userId: '$userId', year: '$year' })
  wiredSections(result) {
    this._wiredResult = result;
    const { data, error } = result || {};
    if (data) {
      this.lastError = null;
      this.sections = (Array.isArray(data) ? data : []).map((sec, si) => ({
        _key: sec?.id ?? `sec-${si}`,
        id: sec?.id ?? null,
        name: sec?.name ?? 'Untitled section',
        objectives: (Array.isArray(sec.objectives) ? sec.objectives : []).map((o, oi) => ({
          _key: o?.id ?? `obj-${si}-${oi}`,
          id: o?.id ?? null,
          _id: o?.Id ?? o?.id ?? null,
          name: o?.name ?? 'Untitled objective',
          keyResults: (Array.isArray(o.keyResults) ? o.keyResults : []).map((k, ki) => {
            const tt = k?.targetType ?? k?.Target_Type__c ?? null;
            return {
              _key:       k?.id ?? `kr-${si}-${oi}-${ki}`,
              id:         k?.id ?? null,
              _id:        k?.Id ?? k?.id ?? null,
              name:       k?.name ?? 'Key Result',
              targetType: tt,
              typeLabel:  this.formatType(tt),
              target:     k?.target ?? k?.Target ?? k?.targetNumber ?? k?.Target_Number__c ?? null,
              achieved:   k?.achieved ?? null
            };
          })
        }))
      }));
      this.updateSelectedUserLabel();
    } else if (error) {
      this.sections = [];
      this.lastError = error?.body?.message || error?.message || 'Load error';
    }
  }

  // pretty label for type
  formatType(tt) {
    if (!tt) return '';
    const map = {
      Calls: 'Calls',
      Events: 'Events',
      Opportunities: 'Opportunities',
      Contracts: 'Contracts',
      Leads_Web: 'Leads (Web)',
      Surveys: 'Surveys',
      Reviews: 'Reviews',
      Google_Reviews: 'Google Reviews',
      Case_Studies: 'Case Studies'
    };
    return map[tt] || String(tt);
  }

  // users
  async initUsers() {
    try {
      const rows = await listActiveUsers({ limitSize: 100 });
      this.userOptions = (rows || []).map(r => ({ label: r.label ?? r.Name, value: r.value ?? r.Id }));
      this.updateSelectedUserLabel();
    } catch {
      this.userOptions = [];
    }
  }

  // section picklist for objective modal
  async refreshSections() {
    try {
      const rows = await listSections({ userId: this.userId, year: this.year });
      this.sectionOptions = (rows || []).map(r => ({ label: r.label ?? r.Name, value: r.value ?? r.Id }));
    } catch {
      this.sectionOptions = [];
    }
  }

  // filters
  selectedUserLabel = '';
  handleYearPick(e){ this.year = e.detail.value; }
  handleUserPick(e){ this.userId = e.detail.value; this.updateSelectedUserLabel(); }
  updateSelectedUserLabel() {
    const found = (this.userOptions || []).find(o => o.value === this.userId);
    this.selectedUserLabel = found?.label || '—';
  }

  // global menu
  handleMenuSelect = (e) => {
    const v = e.detail.value;
    if (v === 'newSection')  this.showSectionModal = true;
    if (v === 'newKeyResult') { this.krPresetObjectiveId = null; this.krPresetType = null; this.showKrModal = true; }
    if (v === 'newObjective') {
      this.objName = '';
      this.objYear = this.year;
      this.objSectionId = null;
      this.refreshSections();
      this.showObjectiveModal = true;
    }
  };

  // open KR modal from a specific card (with optional preset type)
  openKrForObjective = (evt) => {
    const { objectiveId, targetType } = evt.detail || {};
    this.krPresetObjectiveId = objectiveId || null;
    this.krPresetType = targetType || null;
    this.showKrModal = true;
  };

  // objective modal
  handleObjName(e){ this.objName = e.detail.value; }
  handleObjYear(e){ this.objYear = e.detail.value; }
  handleObjSection(e){ this.objSectionId = e.detail.value; }
  closeObjectiveModal(){ this.showObjectiveModal = false; }

  async createObjective() {
    try {
      await createObjectiveFull({
        name: this.objName,
        userId: this.userId,
        year: parseInt(this.objYear,10),
        sectionId: this.objSectionId
      });
      this.showObjectiveModal = false;
      await this.refreshBoard();
      this.toast('Objective created','success');
    } catch (e) {
      this.toast(e?.body?.message || e?.message || 'Create failed','error');
    }
  }

  // section modal
  closeSectionModal = () => { this.showSectionModal = false; };
  sectionCreated = async () => {
    this.showSectionModal = false;
    await this.refreshBoard();
    this.toast('Section created', 'success');
  };

  // KR modal
  closeKrModal(){ this.showKrModal = false; }
  async krCreated(){
    this.showKrModal = false;
    await this.refreshBoard();
    this.toast('Key result created','success');
  }

  // utils
  get showEmpty(){ return !this.lastError && this.sections && this.sections.length === 0; }
  toast(title, variant){ this.dispatchEvent(new ShowToastEvent({ title, variant })); }

  // refresh
  async refreshBoard() {
    if (this._wiredResult) {
      await refreshApex(this._wiredResult);
    }
  }

  // Build a fresh picklist from what's on the page (includes just-created objective)
  get objectiveOptionsFromBoard() {
    const opts = [];
    (this.sections || []).forEach(sec => {
      (sec.objectives || []).forEach(o => {
        const id = o._id || o.id;
        if (id) opts.push({ label: `${o.name} — ${sec.name}`, value: id });
      });
    });
    return opts;
  }

  // When a card asks to create a KR
  openKrForObjective = (evt) => {
    const { objectiveId, targetType } = evt.detail || {};
    this.krPresetObjectiveId = objectiveId || null;
    this.krPresetType = targetType || null;
    this.showKrModal = true;
  };

  // --- Prevent objective drag while user reorders KRs inside a card ---
  suspendObjDrag = (evt) => { evt.currentTarget.draggable = false; };
  resumeObjDrag  = (evt) => { evt.currentTarget.draggable = true; };

  // lifecycle + DnD for objectives (unchanged from your version)
  connectedCallback() {
    if (!this.year)   this.year = new Date().getFullYear();
    if (!this.userId) this.userId = USER_ID;

    if (!this.yearOptions || this.yearOptions.length === 0) {
      const y = new Date().getFullYear();
      this.yearOptions = Array.from({ length: 7 }, (_, i) => y - 3 + i)
        .map(v => ({ label: String(v), value: String(v) }));
    }
    this.objYear = this.year;
    this.initUsers();

    window.addEventListener('focus', this.handleWindowFocus);
    document.addEventListener('visibilitychange', this.handleVisibilityChange);
  }
  disconnectedCallback() {
    window.removeEventListener('focus', this.handleWindowFocus);
    document.removeEventListener('visibilitychange', this.handleVisibilityChange);
  }

  handleWindowFocus = () => this._showAllScrollbarsOnce();
  handleVisibilityChange = () => { if (!document.hidden) this._showAllScrollbarsOnce(); };

  renderedCallback() { this._bindScrollRows(); }
  _bindScrollRows() {
    const rows = this.template.querySelectorAll('.okr-row-container');
    rows.forEach(row => {
      if (row._wheelBound) return;
      row._wheelBound = true;
      row.addEventListener('mouseenter', () => this._showScrollbar(row));
      row.addEventListener('mouseleave', () => this._hideScrollbarSoon(row));
      row.addEventListener('wheel', (evt) => {
        if (Math.abs(evt.deltaY) > Math.abs(evt.deltaX)) {
          row.scrollLeft += evt.deltaY;
          evt.preventDefault();
        }
        this._showScrollbar(row);
        this._hideScrollbarSoon(row);
      }, { passive: false });
    });
  }
  _showAllScrollbarsOnce() {
    this.template.querySelectorAll('.okr-row-container').forEach(r => this._showScrollbar(r));
    this.template.querySelectorAll('.okr-row-container').forEach(r => this._hideScrollbarSoon(r));
  }
  _showScrollbar(el) { el.classList.add('show-scrollbar'); }
  _hideScrollbarSoon(el) { clearTimeout(el._sbTimer); el._sbTimer = setTimeout(() => el.classList.remove('show-scrollbar'), 800); }

  handleDataChanged = async () => { await this.refreshBoard(); };

  // ===== DnD — Objectives within section (your existing logic) =====
  _dragObj = { id: null, placeholder: null, autoscroll: null };

  handleObjDragStart = (evt) => {
    const li = evt.currentTarget;
    this._dragObj.id = li.dataset.objId;
    this._dragObj.el = li;

    if (evt.dataTransfer) {
      evt.dataTransfer.effectAllowed = 'move';
      evt.dataTransfer.setData('text/plain', this._dragObj.id);
      try { evt.dataTransfer.setDragImage(li, 20, 20); } catch(e) { /* ok */ }
    }

    li.classList.add('is-dragging');
    li.classList.add('left-behind');

    const ph = document.createElement('li');
    ph.className = 'okr-col drop-placeholder';
    ph.style.width = `${li.getBoundingClientRect().width}px`;
    this._dragObj.placeholder = ph;
    li.parentElement.insertBefore(ph, li.nextSibling);
  };

  handleObjDragOver = (evt) => {
    evt.preventDefault();
    const container = evt.currentTarget;
    const ul = container.querySelector('ul.okr-row');
    const ph = this._dragObj.placeholder;
    if (!ph) return;

    this._maybeAutoScroll(container, evt.clientX);

    const afterEl = this._getHorizontalAfterElement(ul, evt.clientX);
    if (!afterEl) ul.appendChild(ph);
    else ul.insertBefore(ph, afterEl);
  };

  handleObjDrop = async (evt) => {
    evt.preventDefault();

    const container = evt.currentTarget;
    const ul = container.querySelector('ul.okr-row');
    const { placeholder: ph, el: dragged } = this._dragObj;
    if (!ph || !dragged) { this._cleanupObjDrag(); return; }

    ul.insertBefore(dragged, ph);

    const ids = [...ul.querySelectorAll('li.okr-col')]
      .map(el => el.dataset.objId)
      .filter(Boolean);

    const allContainers = [...this.template.querySelectorAll('.okr-row-container')];
    const secIdx = allContainers.indexOf(container);
    if (secIdx > -1) {
      const current = [...this.sections[secIdx].objectives];
      const byId = new Map(current.map(o => [o._id || o.id, o]));
      this.sections[secIdx].objectives = ids.map(id => byId.get(id)).filter(Boolean);
      this.sections = [...this.sections];
    }

    try {
      await updateObjectiveOrder({ orderedIds: ids });
      this.toast('Objective order updated', 'success');
    } catch (e) {
      this.toast(e?.body?.message || e?.message || 'Failed to update order', 'error');
      await this.refreshBoard();
    } finally {
      this._cleanupObjDrag();
    }
  };

  handleObjDragEnd = () => this._cleanupObjDrag();
  _cleanupObjDrag(){
    const d = this._dragObj;
    if (d.autoscroll) cancelAnimationFrame(d.autoscroll);
    if (d.placeholder?.parentElement) d.placeholder.parentElement.removeChild(d.placeholder);
    if (d.el) { d.el.classList.remove('is-dragging'); d.el.classList.remove('left-behind'); }
    this._dragObj = { id: null, el: null, placeholder: null, autoscroll: null };
  }
  _getHorizontalAfterElement(ul, x) {
    const els = [...ul.querySelectorAll('li.okr-col:not(.drop-placeholder):not(.is-dragging)')];
    let closest = null, closestOffset = Number.NEGATIVE_INFINITY;
    for (const el of els) {
      const box = el.getBoundingClientRect();
      const offset = x - (box.left + box.width / 2);
      if (offset < 0 && offset > closestOffset) { closestOffset = offset; closest = el; }
    }
    return closest;
  }
  _maybeAutoScroll(scrollDiv, clientX) {
    const edge = 40, speed = 12;
    const step = () => {
      const rect = scrollDiv.getBoundingClientRect();
      if (clientX < rect.left + edge) scrollDiv.scrollLeft -= speed;
      else if (clientX > rect.right - edge) scrollDiv.scrollLeft += speed;
      this._dragObj.autoscroll = requestAnimationFrame(step);
    };
    if (!this._dragObj.autoscroll) this._dragObj.autoscroll = requestAnimationFrame(step);
  }
}
