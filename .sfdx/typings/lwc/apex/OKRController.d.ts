declare module "@salesforce/apex/OKRController.ping" {
  export default function ping(): Promise<any>;
}
declare module "@salesforce/apex/OKRController.getSectionsWithObjectives" {
  export default function getSectionsWithObjectives(param: {userId: any, year: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.createSection" {
  export default function createSection(param: {name: any, userId: any, year: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.createObjectiveFull" {
  export default function createObjectiveFull(param: {name: any, userId: any, year: any, sectionId: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.createObjective" {
  export default function createObjective(param: {name: any, userId: any, year: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.createKeyResult" {
  export default function createKeyResult(param: {objectiveId: any, name: any, targetType: any, targetNumber: any, eventTypeFilter: any, contractTypeFilter: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.updateObjectiveOrder" {
  export default function updateObjectiveOrder(param: {orderedIds: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.quickLogForKr" {
  export default function quickLogForKr(param: {krId: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.getKRCounts" {
  export default function getKRCounts(param: {krIds: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.updateKeyResultOrder" {
  export default function updateKeyResultOrder(param: {objectiveId: any, orderedIds: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.listActiveUsers" {
  export default function listActiveUsers(param: {limitSize: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.listSections" {
  export default function listSections(param: {userId: any, year: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.listObjectives" {
  export default function listObjectives(param: {userId: any, year: any}): Promise<any>;
}
declare module "@salesforce/apex/OKRController.listEventTypeValues" {
  export default function listEventTypeValues(): Promise<any>;
}
declare module "@salesforce/apex/OKRController.listContractTypeValues" {
  export default function listContractTypeValues(): Promise<any>;
}
declare module "@salesforce/apex/OKRController.getObjectives" {
  export default function getObjectives(param: {userId: any, year: any}): Promise<any>;
}
