import { LightningElement, api } from 'lwc';
import updateKeyResultOrder from '@salesforce/apex/OKRController.updateKeyResultOrder';

export default class OkrObjectiveCard extends LightningElement {
  @api objective; // { id/_id, name, keyResults:[...] }

  // Menu shows quick “create KR with type preselected”
  typeMenu = ['Calls','Events','Opportunities','Contracts','Leads_Web','Surveys','Reviews','Google_Reviews','Case_Studies'];
  get typeMenuItems() {
    const seen = new Set();
    const items = [];
    (this.objective?.keyResults || []).forEach(kr => {
      const t = kr?.targetType;
      if (t && !seen.has(t)) {
        seen.add(t);
        items.push({ value: `TYPE__${t}`, label: String(t).replace('_',' ') });
      }
    });
    return items;
  }

  handleTypeAction(e){
    const v = e.detail.value;
    if (v === 'NEW_KR') {
      this.dispatchEvent(new CustomEvent('createkr', {
        detail: { objectiveId: this.objective._id || this.objective.id }
      }));
      return;
    }
    if (v && v.startsWith('TYPE__')) {
      const type = v.split('TYPE__')[1];
      this.dispatchEvent(new CustomEvent('createkr', {
        detail: { objectiveId: this.objective._id || this.objective.id, targetType: type }
      }));
    }
  }

  /* =========================
   * DnD for KRs (unchanged)
   * =======================*/
  _dragKr = { id: null, el: null, placeholder: null };

  handleKrDragStart = (evt) => {
    evt.stopPropagation();
    this.dispatchEvent(new CustomEvent('krdragstart', { bubbles:true, composed:true }));
    const li = evt.currentTarget;
    this._dragKr.id = li.dataset.krId;
    this._dragKr.el = li;

    if (evt.dataTransfer) {
      evt.dataTransfer.effectAllowed = 'move';
      evt.dataTransfer.setData('text/plain', this._dragKr.id);
      try { evt.dataTransfer.setDragImage(li, 16, 16); } catch(e) {}
    }

    li.classList.add('is-dragging');

    const ph = document.createElement('li');
    ph.className = 'slds-item kr-item drop-placeholder';
    ph.style.height = `${li.getBoundingClientRect().height}px`;
    this._dragKr.placeholder = ph;
    li.parentElement.insertBefore(ph, li.nextSibling);
  };

  handleKrDragOver = (evt) => {
    evt.preventDefault();
    const ul = evt.currentTarget;
    const ph = this._dragKr.placeholder;
    if (!ph) return;

    const afterEl = this._getVerticalAfterElement(ul, evt.clientY);
    if (!afterEl) ul.appendChild(ph);
    else ul.insertBefore(ph, afterEl);
  };

  handleKrDrop = async (evt) => {
    evt.preventDefault();
    const ul = evt.currentTarget;
    const { placeholder: ph, el: dragged } = this._dragKr;
    if (!ph || !dragged) { this._cleanupKrDrag(); return; }

    ul.insertBefore(dragged, ph);

    const ids = [...ul.querySelectorAll('li.kr-item')]
      .map(el => el.dataset.krId)
      .filter(Boolean);

    // optimistic reorder
    const current = [...this.objective.keyResults];
    const byId = new Map(current.map(k => [k._id || k.id, k]));
    this.objective.keyResults = ids.map(id => byId.get(id)).filter(Boolean);
    this.objective = { ...this.objective };

    try {
      await updateKeyResultOrder({ objectiveId: this.objective._id || this.objective.id, orderedIds: ids });
      this.dispatchEvent(new CustomEvent('okrchange', { bubbles: true, composed: true }));
    } finally {
      this._cleanupKrDrag();
    }
  };

  handleKrDragEnd = () => this._cleanupKrDrag();

  _cleanupKrDrag(){
    const d = this._dragKr;
    if (d.placeholder?.parentElement) d.placeholder.parentElement.removeChild(d.placeholder);
    if (d.el) d.el.classList.remove('is-dragging');
    this._dragKr = { id: null, el: null, placeholder: null };
    // inform parent to re-enable objective drag
    this.dispatchEvent(new CustomEvent('krdragend', { bubbles:true, composed:true }));
  }

  _getVerticalAfterElement(ul, y) {
    const els = [...ul.querySelectorAll('li.kr-item:not(.drop-placeholder):not(.is-dragging)')];
    let closest = null;
    let closestOffset = Number.NEGATIVE_INFINITY;
    for (const el of els) {
      const box = el.getBoundingClientRect();
      const offset = y - (box.top + box.height / 2);
      if (offset < 0 && offset > closestOffset) {
        closestOffset = offset;
        closest = el;
      }
    }
    return closest;
  }
}
