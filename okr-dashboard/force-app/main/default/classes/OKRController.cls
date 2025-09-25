public with sharing class OKRController {

    // ---------------- DTOs ----------------
    public class KRDTO {
        @AuraEnabled public Id id {get; set;}
        @AuraEnabled public String name {get; set;}
        @AuraEnabled public String targetType {get; set;}
        @AuraEnabled public Decimal target {get; set;}
        @AuraEnabled public Decimal achieved {get; set;}
        @AuraEnabled public Integer progressPct {get; set;}
    }
    public class ObjectiveDTO {
        @AuraEnabled public Id id {get; set;}
        @AuraEnabled public String name {get; set;}
        @AuraEnabled public List<KRDTO> keyResults {get; set;}
    }
    public class SectionDTO {
        @AuraEnabled public Id id {get; set;}
        @AuraEnabled public String name {get; set;}
        @AuraEnabled public List<ObjectiveDTO> objectives {get; set;}
    }
    public class OptionDTO {
        @AuraEnabled public String label {get; set;}
        @AuraEnabled public String value {get; set;}
        public OptionDTO(String l, String v) { label = l; value = v; }
    }

    @AuraEnabled(cacheable=true)
    public static String ping() {
        System.debug('PING CALLED');
        return 'pong';
    }

    // ------------- READ: Sections → Objectives → KRs -------------
    @AuraEnabled(cacheable=true)
    public static List<SectionDTO> getSectionsWithObjectives(Id userId, Integer year) {
        if (userId == null || year == null) return new List<SectionDTO>();

        List<Section__c> secs = [
            SELECT Id, Name, Sequence__c
            FROM Section__c
            WHERE Owner__c = :userId AND Year__c = :year
            ORDER BY Sequence__c NULLS LAST, Name
        ];
        if (secs.isEmpty()) return new List<SectionDTO>();

        Map<Id, SectionDTO> secMap = new Map<Id, SectionDTO>();
        for (Section__c s : secs) {
            SectionDTO dto = new SectionDTO();
            dto.id = s.Id;
            dto.name = s.Name;
            dto.objectives = new List<ObjectiveDTO>();
            secMap.put(s.Id, dto);
        }

        List<Objective__c> objs = [
            SELECT Id, Name, Section__c, Sequence__c
            FROM Objective__c
            WHERE Section__c IN :secMap.keySet()
            ORDER BY Sequence__c NULLS LAST, Name
        ];

        Map<Id, List<Objective__c>> objsBySec = new Map<Id, List<Objective__c>>();
        for (Objective__c o : objs) {
            if (!objsBySec.containsKey(o.Section__c)) {
                objsBySec.put(o.Section__c, new List<Objective__c>());
            }
            objsBySec.get(o.Section__c).add(o);
        }

        Map<Id, List<Key_Result__c>> krsByObj = new Map<Id, List<Key_Result__c>>();
        if (!objs.isEmpty()) {
            for (Key_Result__c kr : [
                SELECT Id, Name, Objective__c, Target_Type__c, Target_Number__c,
                       Event_Type_Filter__c, Contract_Type_Filter__c, Sequence__c
                FROM Key_Result__c
                WHERE Objective__c IN :objs
                ORDER BY Sequence__c NULLS LAST, Name
            ]) {
                if (!krsByObj.containsKey(kr.Objective__c)) {
                    krsByObj.put(kr.Objective__c, new List<Key_Result__c>());
                }
                krsByObj.get(kr.Objective__c).add(kr);
            }
        }

        List<SectionDTO> out = new List<SectionDTO>();
        for (Section__c s : secs) {
            SectionDTO sDto = secMap.get(s.Id);
            List<Objective__c> oList = objsBySec.get(s.Id);
            if (oList != null) {
                for (Objective__c o : oList) {
                    ObjectiveDTO oDto = new ObjectiveDTO();
                    oDto.id = o.Id;
                    oDto.name = o.Name;
                    oDto.keyResults = new List<KRDTO>();

                    List<Key_Result__c> kids = krsByObj.get(o.Id);
                    if (kids != null) {
                        for (Key_Result__c kr : kids) {
                            KRDTO k = new KRDTO();
                            k.id = kr.Id;
                            k.name = kr.Name;
                            k.targetType = String.valueOf(kr.Target_Type__c);
                            k.target = (kr.Target_Number__c == null) ? 0 : kr.Target_Number__c;

                            Decimal achieved = computeAchieved(kr);
                            k.achieved = achieved;
                            k.progressPct = (k.target == null || k.target == 0)
                                ? 0
                                : Integer.valueOf(Math.min(100, (achieved / k.target) * 100));

                            oDto.keyResults.add(k);
                        }
                    }
                    sDto.objectives.add(oDto);
                }
            }
            out.add(sDto);
        }
        return out;
    }

    // ------------- Progress calculation per KR -------------
    private static Decimal computeAchieved(Key_Result__c kr){
        String t = String.valueOf(kr.Target_Type__c);

        if (t == 'Calls'){
            Integer c = [SELECT COUNT() FROM Task
                         WHERE Key_Result__c = :kr.Id
                           AND Status IN ('Completed','Done','Closed','Completed - Logged')
                           AND (TaskSubtype = 'Call' OR Type = 'Call')];
            return Decimal.valueOf(c);
        } else if (t == 'Events'){
            Set<String> types = new Set<String>();
            if (kr.Event_Type_Filter__c != null) types.addAll(kr.Event_Type_Filter__c.split(';'));
            if (types.isEmpty()){
                Integer c = [SELECT COUNT() FROM Event WHERE Key_Result__c = :kr.Id];
                return Decimal.valueOf(c);
            } else {
                Integer c = [SELECT COUNT() FROM Event WHERE Key_Result__c = :kr.Id AND Type IN :types];
                return Decimal.valueOf(c);
            }
        } else if (t == 'Opportunities'){
            Integer c = [SELECT COUNT() FROM Opportunity WHERE Key_Result__c = :kr.Id];
            return Decimal.valueOf(c);
        } else if (t == 'Contracts'){
            Set<String> ct = new Set<String>();
            if (kr.Contract_Type_Filter__c != null) ct.addAll(kr.Contract_Type_Filter__c.split(';'));
            if (ct.isEmpty()){
                Integer c = [SELECT COUNT() FROM Contract WHERE Key_Result__c = :kr.Id];
                return Decimal.valueOf(c);
            } else {
                Integer c = [SELECT COUNT() FROM Contract WHERE Key_Result__c = :kr.Id AND Contract_Type__c IN :ct];
                return Decimal.valueOf(c);
            }
        } else if (t == 'Leads_Web'){
            Integer c = [SELECT COUNT() FROM Lead WHERE Key_Result__c = :kr.Id AND LeadSource = 'Web'];
            return Decimal.valueOf(c);
        } else if (t == 'Surveys'){
            Integer c = [SELECT COUNT() FROM Survey__c WHERE Key_Result__c = :kr.Id];
            return Decimal.valueOf(c);
        } else if (t == 'Reviews'){
            Integer c = [SELECT COUNT() FROM Review__c WHERE Key_Result__c = :kr.Id];
            return Decimal.valueOf(c);
        } else if (t == 'Google_Reviews'){
            Integer c = [SELECT COUNT() FROM Google_Review__c WHERE Key_Result__c = :kr.Id];
            return Decimal.valueOf(c);
        } else if (t == 'Case_Studies'){
            Integer c = [SELECT COUNT() FROM Case_Study__c WHERE Key_Result__c = :kr.Id];
            return Decimal.valueOf(c);
        }
        return 0;
    }

    // ------------- Writers (Create/Order) -------------
    @AuraEnabled
    public static Id createSection(String name, Id userId, Integer year) {
        if (String.isBlank(name) || userId == null || year == null)
            throw new AuraHandledException('Name, user, and year are required.');

        Integer nextSeq = 1;
        AggregateResult ar = [
            SELECT MAX(Sequence__c) maxSeq
            FROM Section__c
            WHERE Owner__c = :userId AND Year__c = :year
        ];
        if (ar != null && ar.get('maxSeq') != null) {
            Decimal d = (Decimal) ar.get('maxSeq');
            nextSeq = d == null ? 1 : d.intValue() + 1;
        }

        Section__c s = new Section__c(
            Name        = name.trim(),
            Owner__c    = userId,
            Year__c     = year,
            Sequence__c = nextSeq
        );
        insert s;
        return s.Id;
    }

    @AuraEnabled
    public static Id createObjectiveFull(String name, Id userId, Integer year, Id sectionId) {
        if (String.isBlank(name) || userId == null || year == null || sectionId == null)
            throw new AuraHandledException('Name, user, year, and section are required.');

        Integer nextSeq = 1;
        AggregateResult ar = [
            SELECT MAX(Sequence__c) maxSeq
            FROM Objective__c
            WHERE Section__c = :sectionId
        ];
        if (ar != null && ar.get('maxSeq') != null) {
            Decimal d = (Decimal) ar.get('maxSeq');
            nextSeq = d == null ? 1 : d.intValue() + 1;
        }

        Objective__c o = new Objective__c(
            Name        = name.trim(),
            Section__c  = sectionId,
            Sequence__c = nextSeq
        );
        insert o;
        return o.Id;
    }

    @AuraEnabled
    public static Id createObjective(String name, Id userId, Integer year) {
        if (String.isBlank(name) || userId == null || year == null)
            throw new AuraHandledException('Name, user, and year are required.');

        // Find a section for this user/year; create one if none exists
        Section__c sec;
        List<Section__c> secs = [
            SELECT Id
            FROM Section__c
            WHERE Owner__c = :userId AND Year__c = :year
            ORDER BY Sequence__c NULLS LAST, CreatedDate
            LIMIT 1
        ];
        if (!secs.isEmpty()) {
            sec = secs[0];
        } else {
            Id secId = createSection('Auto Section', userId, year);
            sec = new Section__c(Id = secId);
        }
        return createObjectiveFull(name, userId, year, sec.Id);
    }


    @AuraEnabled
    public static Id createKeyResult(Id objectiveId, String name, String targetType,
                                     Decimal targetNumber, List<String> eventTypeFilter,
                                     List<String> contractTypeFilter) {
        if (objectiveId == null || String.isBlank(name) || String.isBlank(targetType))
            throw new AuraHandledException('Objective, name, and type are required.');

        Integer nextSeq = 1;
        AggregateResult ar = [
            SELECT MAX(Sequence__c) maxSeq
            FROM Key_Result__c
            WHERE Objective__c = :objectiveId
        ];
        if (ar != null && ar.get('maxSeq') != null) {
            Decimal d = (Decimal) ar.get('maxSeq');
            nextSeq = d == null ? 1 : d.intValue() + 1;
        }

        Key_Result__c k = new Key_Result__c(
            Objective__c        = objectiveId,
            Name                = name.trim(),
            Target_Type__c      = targetType,
            Target_Number__c    = (targetNumber == null ? 0 : targetNumber),
            Sequence__c         = nextSeq
        );
        if (eventTypeFilter != null && !eventTypeFilter.isEmpty()) {
            k.Event_Type_Filter__c = String.join(eventTypeFilter, ';');
        }
        if (contractTypeFilter != null && !contractTypeFilter.isEmpty()) {
            k.Contract_Type_Filter__c = String.join(contractTypeFilter, ';');
        }
        insert k;
        return k.Id;
    }

    @AuraEnabled
    public static void updateObjectiveOrder(List<Id> orderedIds) {
        if (orderedIds == null || orderedIds.isEmpty()) return;
        Integer i = 1;
        List<Objective__c> ups = new List<Objective__c>();
        for (Id idd : orderedIds) {
            ups.add(new Objective__c(Id = idd, Sequence__c = i++));
        }
        update ups;
    }

    @AuraEnabled
    public static Integer quickLogForKr(Id krId) {
        if (krId == null) throw new AuraHandledException('KR Id required');

        Key_Result__c kr = [
            SELECT Id, Target_Type__c, Event_Type_Filter__c, Contract_Type_Filter__c
            FROM Key_Result__c
            WHERE Id = :krId
            LIMIT 1
        ];

        try {
            Datetime nowDt = Datetime.now();
            String stamp = nowDt.format('yyyy-MM-dd HH:mm');

            if (kr.Target_Type__c == 'Calls') {
                Task t = new Task(
                    Subject        = 'Call',
                    Status         = 'Completed',
                    TaskSubtype    = 'Call',
                    Key_Result__c  = kr.Id
                );
                insert t;

            } else if (kr.Target_Type__c == 'Events') {
                Event ev = new Event(
                    Subject         = 'Quick Event',
                    StartDateTime   = nowDt,
                    EndDateTime     = nowDt.addMinutes(30),
                    IsAllDayEvent   = false,
                    Key_Result__c   = kr.Id
                );
                insert ev;

            } else if (kr.Target_Type__c == 'Surveys') {
                Survey__c s = new Survey__c(
                    Name            = 'Quick Survey ' + stamp,
                    Key_Result__c   = kr.Id
                );
                insert s;

            } else if (kr.Target_Type__c == 'Reviews') {
                Review__c r = new Review__c(
                    Name            = 'Quick Review ' + stamp,
                    Key_Result__c   = kr.Id
                );
                insert r;

            } else if (kr.Target_Type__c == 'Google_Reviews') {
                Google_Review__c g = new Google_Review__c(
                    Name            = 'Quick Google Review ' + stamp,
                    Key_Result__c   = kr.Id
                );
                insert g;

            } else if (kr.Target_Type__c == 'Case_Studies') {
                Case_Study__c cs = new Case_Study__c(
                    Name            = 'Quick Case Study ' + stamp,
                    Key_Result__c   = kr.Id
                );
                insert cs;

            } else {
                throw new AuraHandledException('Quick add not supported for type: ' + kr.Target_Type__c);
            }

        } catch (DmlException e) {
            throw new AuraHandledException('Failed to create related record: ' + e.getDmlMessage(0));
        }

        Decimal achieved = computeAchieved(kr);
        return Integer.valueOf(achieved);
    }

    @AuraEnabled(cacheable=false)
    public static Map<Id, Integer> getKRCounts(List<Id> krIds) {
        Map<Id, Integer> out = new Map<Id, Integer>();
        if (krIds == null || krIds.isEmpty()) return out;

        Map<Id, String> typeByKr = new Map<Id, String>();
        Map<String, Set<Id>> krByType = new Map<String, Set<Id>>();
        for (Key_Result__c kr : [
            SELECT Id, Target_Type__c
            FROM Key_Result__c
            WHERE Id IN :krIds
        ]) {
            typeByKr.put(kr.Id, String.valueOf(kr.Target_Type__c));
            if (!krByType.containsKey(kr.Target_Type__c)) krByType.put(kr.Target_Type__c, new Set<Id>());
            krByType.get(kr.Target_Type__c).add(kr.Id);
        }

        if (krByType.containsKey('Calls')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Task
                WHERE Key_Result__c IN :krByType.get('Calls')
                AND Status IN ('Completed','Done','Closed','Completed - Logged')
                AND (TaskSubtype = 'Call' OR Type = 'Call')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Events')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Event
                WHERE Key_Result__c IN :krByType.get('Events')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Opportunities')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Opportunity
                WHERE Key_Result__c IN :krByType.get('Opportunities')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Contracts')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Contract
                WHERE Key_Result__c IN :krByType.get('Contracts')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Leads_Web')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Lead
                WHERE Key_Result__c IN :krByType.get('Leads_Web') AND LeadSource = 'Web'
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Surveys')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Survey__c
                WHERE Key_Result__c IN :krByType.get('Surveys')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Reviews')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Review__c
                WHERE Key_Result__c IN :krByType.get('Reviews')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Google_Reviews')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Google_Review__c
                WHERE Key_Result__c IN :krByType.get('Google_Reviews')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        if (krByType.containsKey('Case_Studies')) {
            for (AggregateResult ar : [
                SELECT Key_Result__c k, COUNT(Id) c
                FROM Case_Study__c
                WHERE Key_Result__c IN :krByType.get('Case_Studies')
                GROUP BY Key_Result__c
            ]) out.put((Id) ar.get('k'), (Integer) ar.get('c'));
        }

        for (Id idd : krIds) if (!out.containsKey(idd)) out.put(idd, 0);
        return out;
    }

    @AuraEnabled
    public static void updateKeyResultOrder(Id objectiveId, List<Id> orderedIds) {
        // Allow no-ops safely
        if (objectiveId == null || orderedIds == null) return;

        // 1) Load ALL KRs for the objective in their current order
        List<Key_Result__c> allForObj = [
            SELECT Id, Objective__c, Sequence__c, CreatedDate
            FROM Key_Result__c
            WHERE Objective__c = :objectiveId
            ORDER BY Sequence__c NULLS LAST, CreatedDate
        ];
        if (allForObj.isEmpty()) return;

        // 2) Keep only the provided IDs that actually belong to this objective (preserves safety)
        Set<Id> provided = new Set<Id>(orderedIds);
        Map<Id, Key_Result__c> byId = new Map<Id, Key_Result__c>(allForObj);

        List<Key_Result__c> finalOrder = new List<Key_Result__c>();

        // First: the provided IDs, in the given order (skip any that don't belong)
        for (Id kId : orderedIds) {
            Key_Result__c hit = byId.get(kId);
            if (hit != null) finalOrder.add(hit);
        }

        // Then: any remaining KRs not included above, keeping their current order
        for (Key_Result__c kr : allForObj) {
            if (!provided.contains(kr.Id)) finalOrder.add(kr);
        }

        // 3) Renumber Sequence__c 1..N consistently
        Integer seq = 1;
        List<Key_Result__c> ups = new List<Key_Result__c>();
        for (Key_Result__c kr : finalOrder) {
            // Update only if changed (avoids unnecessary DML)
            if (kr.Sequence__c == null || kr.Sequence__c != seq) {
                ups.add(new Key_Result__c(Id = kr.Id, Sequence__c = seq));
            }
            seq++;
        }
        if (!ups.isEmpty()) update ups;
    }


    // ------------- Lists / Picklists -------------
    @AuraEnabled(cacheable=true)
    public static List<OptionDTO> listActiveUsers(Integer limitSize) {
        Integer lim = (limitSize == null || limitSize <= 0) ? 50 : limitSize;
        List<OptionDTO> out = new List<OptionDTO>();
        for (User u : [
            SELECT Id, Name
            FROM User
            WHERE IsActive = true
            ORDER BY Name
            LIMIT :lim
        ]) {
            out.add(new OptionDTO(u.Name, u.Id));
        }
        return out;
    }

    @AuraEnabled(cacheable=true)
    public static List<OptionDTO> listSections(Id userId, Integer year) {
        List<OptionDTO> out = new List<OptionDTO>();
        if (userId == null || year == null) return out;
        for (Section__c s : [
            SELECT Id, Name
            FROM Section__c
            WHERE Owner__c = :userId AND Year__c = :year
            ORDER BY Sequence__c NULLS LAST, Name
        ]) {
            out.add(new OptionDTO(s.Name, s.Id));
        }
        return out;
    }

    @AuraEnabled(cacheable=true)
    public static List<OptionDTO> listObjectives(Id userId, Integer year) {
        List<OptionDTO> out = new List<OptionDTO>();
        List<Objective__c> objs;
        if (userId == null || year == null) {
            objs = [SELECT Id, Name FROM Objective__c ORDER BY CreatedDate DESC LIMIT 500];
        } else {
            objs = [
                SELECT Id, Name
                FROM Objective__c
                WHERE Section__r.Owner__c = :userId AND Section__r.Year__c = :year
                ORDER BY CreatedDate DESC
            ];
        }
        for (Objective__c o : objs) out.add(new OptionDTO(o.Name, o.Id));
        return out;
    }

    @AuraEnabled(cacheable=true)
    public static List<String> listEventTypeValues() {
        Schema.DescribeFieldResult d = Event.Type.getDescribe();
        List<String> vals = new List<String>();
        for (Schema.PicklistEntry pe : d.getPicklistValues()) vals.add(pe.getLabel());
        vals.sort();
        return vals;
    }

    @AuraEnabled(cacheable=true)
    public static List<String> listContractTypeValues() {
        Schema.DescribeFieldResult d = Contract.Contract_Type__c.getDescribe();
        List<String> vals = new List<String>();
        for (Schema.PicklistEntry pe : d.getPicklistValues()) vals.add(pe.getLabel());
        vals.sort();
        return vals;
    }

    // -------- NEW: wrapper used by your test --------
    @AuraEnabled(cacheable=true)
    public static List<ObjectiveDTO> getObjectives(Id userId, Integer year) {
        List<ObjectiveDTO> out = new List<ObjectiveDTO>();
        if (userId == null || year == null) return out;
        for (Objective__c o : [
            SELECT Id, Name
            FROM Objective__c
            WHERE Section__r.Owner__c = :userId
              AND Section__r.Year__c  = :year
            ORDER BY CreatedDate DESC
        ]) {
            ObjectiveDTO dto = new ObjectiveDTO();
            dto.id = o.Id;
            dto.name = o.Name;
            dto.keyResults = new List<KRDTO>();
            out.add(dto);
        }
        return out;
    }
}
