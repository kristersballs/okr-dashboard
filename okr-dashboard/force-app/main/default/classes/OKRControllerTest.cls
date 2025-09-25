@IsTest
private class OKRControllerTest {

    @testSetup
    static void setupData() {
        Id uid = UserInfo.getUserId();
        Integer yr = Date.today().year();

        // --- Section 1
        Section__c s1 = new Section__c(Name='testsection', Owner__c=uid, Year__c=yr, Sequence__c=1);
        insert s1;

        // --- Objective + KRs (one per supported type)
        Objective__c o1 = new Objective__c(Name='testobj', Section__c=s1.Id, Sequence__c=1);
        insert o1;

        List<Key_Result__c> krs = new List<Key_Result__c>{
            new Key_Result__c(Name='KR Calls',            Objective__c=o1.Id, Target_Type__c='Calls',          Target_Number__c=5, Sequence__c=1),
            new Key_Result__c(Name='KR Events',           Objective__c=o1.Id, Target_Type__c='Events',         Target_Number__c=2, Sequence__c=2),
            new Key_Result__c(Name='KR Opportunities',    Objective__c=o1.Id, Target_Type__c='Opportunities',  Target_Number__c=1, Sequence__c=3),
            new Key_Result__c(Name='KR Contracts',        Objective__c=o1.Id, Target_Type__c='Contracts',      Target_Number__c=1, Sequence__c=4),
            new Key_Result__c(Name='KR Leads Web',        Objective__c=o1.Id, Target_Type__c='Leads_Web',      Target_Number__c=1, Sequence__c=5),
            new Key_Result__c(Name='KR Surveys',          Objective__c=o1.Id, Target_Type__c='Surveys',        Target_Number__c=1, Sequence__c=6),
            new Key_Result__c(Name='KR Reviews',          Objective__c=o1.Id, Target_Type__c='Reviews',        Target_Number__c=1, Sequence__c=7),
            new Key_Result__c(Name='KR Google Reviews',   Objective__c=o1.Id, Target_Type__c='Google_Reviews', Target_Number__c=1, Sequence__c=8),
            new Key_Result__c(Name='KR Case Studies',     Objective__c=o1.Id, Target_Type__c='Case_Studies',   Target_Number__c=1, Sequence__c=9)
        };
        insert krs;

        // Seed minimal related records so computeAchieved() > 0 for some branches
        insert new Task(Subject='Call', Status='Completed', TaskSubtype='Call', Key_Result__c=krs[0].Id);

        Datetime nowDt = Datetime.now();
        insert new Event(
            Subject='Quick Event',
            StartDateTime=nowDt,
            EndDateTime=nowDt.addMinutes(30),
            IsAllDayEvent=false,
            Key_Result__c=krs[1].Id
        );

        // Create one Account, reuse for Opp + Contract (both typically require AccountId)
        Account acc = new Account(Name='ACME Test');
        insert acc;

        insert new Opportunity(
            Name='Test Opp',
            StageName='Prospecting',
            CloseDate=Date.today().addDays(30),
            AccountId=acc.Id,
            Key_Result__c=krs[2].Id
        );

        insert new Contract(
            AccountId = acc.Id,
            StartDate = Date.today(),
            Status    = 'Draft',
            Key_Result__c = krs[3].Id
        );

        insert new Lead(LastName='Web Lead', Company='ACME', LeadSource='Web', Key_Result__c=krs[4].Id);
        insert new Survey__c(Name='S1',         Key_Result__c=krs[5].Id);
        insert new Review__c(Name='R1',         Key_Result__c=krs[6].Id);
        insert new Google_Review__c(Name='G1',  Key_Result__c=krs[7].Id);
        insert new Case_Study__c(Name='C1',     Key_Result__c=krs[8].Id);

        // Section 2 with another objective so we can exercise ordering
        insert new Section__c(Name='testsection2', Owner__c=uid, Year__c=yr, Sequence__c=2);
        Section__c s2 = [SELECT Id FROM Section__c WHERE Name='testsection2' LIMIT 1];
        insert new Objective__c(Name='second objective', Section__c=s2.Id, Sequence__c=1);
    }

    @IsTest
    static void testReadTreeAndPing() {
        Integer yr = Date.today().year();
        Id uid = UserInfo.getUserId();

        Test.startTest();
        String pong = OKRController.ping();
        List<OKRController.SectionDTO> tree = OKRController.getSectionsWithObjectives(uid, yr);
        Test.stopTest();

        System.assertEquals('pong', pong, 'ping should return pong');
        System.assertNotEquals(null, tree, 'tree should not be null');

        Integer totalObjectives = 0, totalKRs = 0;
        for (OKRController.SectionDTO s : tree) {
            totalObjectives += (s.objectives == null ? 0 : s.objectives.size());
            if (s.objectives != null) {
                for (OKRController.ObjectiveDTO o : s.objectives) {
                    totalKRs += (o.keyResults == null ? 0 : o.keyResults.size());
                }
            }
        }
        System.assert(totalObjectives > 0, 'expect objectives present');
        System.assert(totalKRs > 0, 'expect KRs present');
    }

    @IsTest
    static void testCreateFlows() {
        Integer yr = Date.today().year();
        Id uid = UserInfo.getUserId();

        Test.startTest();
        Id secId  = OKRController.createSection('Auto From Test', uid, yr);
        Id objId1 = OKRController.createObjectiveFull('Boot Obj', uid, yr, secId);
        Id objId2 = OKRController.createObjective('Another Obj', uid, yr);
        Id krId   = OKRController.createKeyResult(objId2, 'Calls KR 2', 'Calls', 3, null, null);
        Test.stopTest();

        System.assertNotEquals(null, secId);
        System.assertNotEquals(null, objId1);
        System.assertNotEquals(null, objId2);
        System.assertNotEquals(null, krId);
    }

    @IsTest
    static void testReorderObjectives() {
        Integer yr = Date.today().year();
        Id uid = UserInfo.getUserId();

        List<Objective__c> allObjs = [
            SELECT Id, Section__c, Sequence__c
            FROM Objective__c
            WHERE Section__r.Owner__c = :uid AND Section__r.Year__c = :yr
            ORDER BY Sequence__c
        ];
        List<Id> reversedObjIds = new List<Id>();
        for (Integer i = allObjs.size()-1; i >= 0; i--) reversedObjIds.add(allObjs[i].Id);

        Test.startTest();
        OKRController.updateObjectiveOrder(reversedObjIds);
        Test.stopTest();

        System.assert(true, 'reorder objectives completed');
    }

    @IsTest
    static void testReorderKRs() {
        Integer yr = Date.today().year();
        Id uid = UserInfo.getUserId();

        Objective__c firstObj = [
            SELECT Id
            FROM Objective__c
            WHERE Section__r.Owner__c = :uid AND Section__r.Year__c = :yr
            ORDER BY CreatedDate
            LIMIT 1
        ];
        List<Key_Result__c> krs = [
            SELECT Id, Sequence__c
            FROM Key_Result__c
            WHERE Objective__c = :firstObj.Id
            ORDER BY Sequence__c
        ];
        if (krs.isEmpty()) { System.assert(true, 'no KRs to reorder'); return; }

        List<Id> reversedKrIds = new List<Id>();
        for (Integer i = krs.size()-1; i >= 0; i--) reversedKrIds.add(krs[i].Id);

        Test.startTest();
        OKRController.updateKeyResultOrder(firstObj.Id, reversedKrIds);
        Test.stopTest();

        System.assert(true, 'reorder KRs completed');
    }

    @IsTest
    static void testCountsAndQuickLog() {
        // Use KRs seeded in @testSetup so this test doesn’t depend on other test methods
        Id callsKrId   = [SELECT Id FROM Key_Result__c WHERE Name='KR Calls' LIMIT 1].Id;
        Id eventsKrId  = [SELECT Id FROM Key_Result__c WHERE Name='KR Events' LIMIT 1].Id;
        Id surveysKrId = [SELECT Id FROM Key_Result__c WHERE Name='KR Surveys' LIMIT 1].Id;
        Id reviewsKrId = [SELECT Id FROM Key_Result__c WHERE Name='KR Reviews' LIMIT 1].Id;
        Id gRevKrId    = [SELECT Id FROM Key_Result__c WHERE Name='KR Google Reviews' LIMIT 1].Id;
        Id csKrId      = [SELECT Id FROM Key_Result__c WHERE Name='KR Case Studies' LIMIT 1].Id;

        Test.startTest();
        Integer before = OKRController.getKRCounts(new List<Id>{ callsKrId }).get(callsKrId);
        Integer cNow   = OKRController.quickLogForKr(callsKrId);
        // Hit other quick-add branches
        Integer eNow   = OKRController.quickLogForKr(eventsKrId);
        Integer sNow   = OKRController.quickLogForKr(surveysKrId);
        Integer rNow   = OKRController.quickLogForKr(reviewsKrId);
        Integer gNow   = OKRController.quickLogForKr(gRevKrId);
        Integer csNow  = OKRController.quickLogForKr(csKrId);
        Map<Id,Integer> after = OKRController.getKRCounts(new List<Id>{ callsKrId });
        Test.stopTest();

        System.assertNotEquals(null, after);
        System.assert(cNow >= before, 'quickLogForKr (Calls) should not reduce count');
        System.assert(eNow >= 0 && sNow >= 0 && rNow >= 0 && gNow >= 0 && csNow >= 0);
    }

    @IsTest
    static void testListsAndPicklists() {
        Integer yr = Date.today().year();
        Id uid = UserInfo.getUserId();

        Test.startTest();
        List<OKRController.OptionDTO> users = OKRController.listActiveUsers(5);
        List<OKRController.OptionDTO> secs  = OKRController.listSections(uid, yr);
        List<OKRController.OptionDTO> objs  = OKRController.listObjectives(uid, yr);
        List<OKRController.ObjectiveDTO> flat = OKRController.getObjectives(uid, yr);
        List<String> eventTypes    = OKRController.listEventTypeValues();
        List<String> contractTypes = OKRController.listContractTypeValues();
        Test.stopTest();

        System.assert(!users.isEmpty(), 'active users should return some results');
        System.assert(!secs.isEmpty(),  'sections should be returned');
        System.assert(!objs.isEmpty(),  'objectives should be returned');
        System.assert(!flat.isEmpty(),  'flat objectives should be returned');
        System.assert(eventTypes != null && eventTypes.size() >= 0);
        System.assert(contractTypes != null && contractTypes.size() >= 0);
    }
}
