import { LightningElement, api } from 'lwc';
import updateObjectiveOrder from '@salesforce/apex/OKRController.updateObjectiveOrder';

export default class OkrSection extends LightningElement {
  @api section; // { id, name, objectives: [...] }
  @api index;

  draggedId;
  dropTargetId;
  dropPosition;

  get isEmpty() {
    return !this.section || !this.section.objectives || this.section.objectives.length === 0;
  }

  get sectionClass() {
    const base = 'slds-m-vertical_medium';
    return (typeof this.index === 'number' && this.index > 0) ? `${base} okr-has-divider` : base;
  }

  handleDragStart(e){
    this.draggedId = e.currentTarget.dataset.objid;
    e.dataTransfer.dropEffect = 'move';
    e.dataTransfer.effectAllowed = 'move';
  }

  handleDragOver(e){
    e.preventDefault();
    const container = e.currentTarget;
    const targetId = container.dataset.objid;
    if (!targetId || targetId === this.draggedId) return;

    const rect = container.getBoundingClientRect();
    const midpoint = rect.top + rect.height / 2;
    const pointerY = e.clientY;

    this.dropTargetId = targetId;
    this.dropPosition = pointerY < midpoint ? 'before' : 'after';

    container.classList.add('okr-drop-target');
    container.classList.toggle('okr-drop-before', this.dropPosition === 'before');
    container.classList.toggle('okr-drop-after', this.dropPosition === 'after');
  }

  async handleDrop(e){
    e.preventDefault();
    const targetId = this.dropTargetId;
    const pos = this.dropPosition;
    const draggedId = this.draggedId;

    this.clearDragState();

    if (!draggedId || !targetId || draggedId === targetId) return;

    const order = (this.section.objectives || []).map(o => o.id);
    const fromIdx = order.indexOf(draggedId);
    if (fromIdx === -1) return;
    order.splice(fromIdx, 1);

    let toIdx = order.indexOf(targetId);
    if (toIdx === -1) return;
    if (pos === 'after') toIdx += 1;
    order.splice(toIdx, 0, draggedId);

    try {
      await updateObjectiveOrder({ orderedIds: order });
      // bubble to parent dashboard; it will call refreshApex
      this.dispatchEvent(new CustomEvent('okrchange', { bubbles:true, composed:true }));
    } catch (err) {
      // eslint-disable-next-line no-console
      console.error(err);
    }
  }

  clearDragState(){
    this.draggedId = null;
    this.dropTargetId = null;
    this.dropPosition = null;
    this.template.querySelectorAll('.okr-draggable').forEach(el => {
      el.classList.remove('okr-drop-target','okr-drop-before','okr-drop-after');
    });
  }
}
