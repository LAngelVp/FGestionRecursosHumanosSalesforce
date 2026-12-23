class ExecutiveFixture {
    String cfg(String key){return HR_ConfigService.getText(key);}
    List<String> texts(String key){return (List<String>)JSON.deserialize(cfg(key),List<String>.class);}
    List<Integer> numbers(String key){return (List<Integer>)JSON.deserialize(cfg(key),List<Integer>.class);}
    List<Decimal> decimals(String key){return (List<Decimal>)JSON.deserialize(cfg(key),List<Decimal>.class);}
    void require(Boolean ok){if(ok!=true){throw HR_Exception.invalidConfig();}}
    void stop(String reason){System.debug(LoggingLevel.INFO,'RH6_BLOCK_'+reason);throw HR_Exception.invalidConfig();}
    List<SObject> find(String plan,String arg,Object value){return HR_DynamicSelector.executeQuery(plan,new Map<String,Object>{arg=>value});}
    Set<Id> ids(List<SObject> rows){return new Map<Id,SObject>(rows).keySet();}
    String prefix=HR_ConfigService.getText('DemoPrefix'),staffPrefix=HR_ConfigService.getText('DemoEmployeePrefix');
    Date today=Date.today();Id actor=UserInfo.getUserId();
    List<String> siteCodes=texts('DemoBranchCodes'),siteNames=texts('DemoBranches'),unitNames=texts('DemoUnits'),jobNames=texts('DemoJobs'),first=texts('DemoFirst'),last=texts('DemoLast');
    List<String> shiftNames=texts('DemoShiftNames'),courseNames=texts('DemoCourses'),openingNames=texts('DemoOpenings'),candidateNames=texts('DemoCandidates'),stages=texts('DemoStages'),cycles=texts('DemoCycles');
    List<Integer> bosses=numbers('DemoManagers'),unitSites=numbers('DemoUnitSites'),jobUnits=numbers('DemoJobUnits'),hours=numbers('DemoHours'),scores=numbers('DemoScores');
    List<String> demoPins=texts('DemoPins');
    List<Decimal> lats=decimals('DemoLats'),lons=decimals('DemoLons'),salaries=decimals('DemoSalaries');
    List<String> unitKeys=new List<String>(),jobKeys=new List<String>(),employeeKeys=new List<String>(),emails=new List<String>();String approvedKey=prefix+'-AP',pendingKey=prefix+'-PE';
    String periodName=cfg('DemoPeriod'),active=cfg('ActiveEmployee'),published=cfg('CoursePublished'),sample=cfg('DemoKind');
    List<SObject> sites,units,jobs,people,shifts,courses,vacancies,candidates,periods,linked;
    void readHeads(){
        sites=find('DemoBranchesByCode','keys',siteCodes);units=find('DemoUnitsByCode','keys',unitKeys);jobs=find('DemoJobsByCode','keys',jobKeys);people=find('DemoPeopleByCode','keys',employeeKeys);
        shifts=find('SeedShiftsByName','keys',shiftNames);courses=find('DemoClasses','keys',courseNames);vacancies=find('DemoOffers','keys',openingNames);candidates=find('SeedCandidatesByEmail','keys',emails);
        periods=find('DemoPeriod','key',periodName);linked=find('MyEmployee','actor',actor);
    }
    void run(){
        require(demoPins.size()==first.size() && new Set<String>(demoPins).size()==demoPins.size());
        require(FeatureManagement.checkPermission('HR_Manage_Enterprise') && FeatureManagement.checkPermission('HR_Approve_Leave'));
        require(siteCodes.size()==2 && siteNames.size()==2 && unitNames.size()==4 && jobNames.size()==6 && first.size()==6 && last.size()==6 && bosses.size()==6 && jobUnits.size()==6 && salaries.size()==6 && courseNames.size()==3 && openingNames.size()==2 && candidateNames.size()==3 && stages.size()==3 && cycles.size()==2);
        for(Integer index=0;index<unitNames.size();index++){unitKeys.add(prefix+'-D'+index);}for(Integer index=0;index<jobNames.size();index++){jobKeys.add(prefix+'-P'+index);employeeKeys.add(staffPrefix+String.valueOf(index+1).leftPad(2,'0'));}
        String domain=cfg('DemoDomain');for(Integer index=0;index<candidateNames.size();index++){emails.add((prefix+'-ats'+index+'@'+domain).toLowerCase());}
        System.debug(LoggingLevel.INFO,'RH6_STAGE_PREFLIGHT');readHeads();Boolean exists=!sites.isEmpty();Integer before=Limits.getDmlStatements();
        if(!exists){
            if(!linked.isEmpty()){
                List<SObject> legacy=find('SeedStaffByCode','keys',new Set<String>{cfg('SeedPrefix')+'-E0'});
                Boolean oldDemo=linked.size()==1 && legacy.size()==1 && !legacy.isEmpty() && legacy[0].Id==linked[0].Id;
                stop(oldDemo?'LEGACY_DEMO_IDENTITY':'OCCUPIED_IDENTITY');
            }
            if(!units.isEmpty()){stop('UNITS');}if(!jobs.isEmpty()){stop('JOBS');}if(!people.isEmpty()){stop('STAFF');}if(!shifts.isEmpty()){stop('SHIFTS');}
            if(!courses.isEmpty()){stop('COURSES');}if(!vacancies.isEmpty()){stop('VACANCIES');}if(!candidates.isEmpty()){stop('CANDIDATES');}if(!periods.isEmpty()){stop('PERIOD');}
            Savepoint checkpoint=Database.setSavepoint();try{createRows();readHeads();verifyRows();}catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{Database.releaseSavepoint(checkpoint);}
        }else{verifyRows();require(Limits.getDmlStatements()==before);}
        Boolean legacyBase=HR_PolicyService.ensureBase();Boolean commercial=coreRows();require(HR_PolicyService.policy('PolicyTimes',null).Id!=null);
        if(!exists || commercial){System.debug(LoggingLevel.INFO,'RH6_ACCEPTED_CREATED');}
        else if(legacyBase){System.debug(LoggingLevel.INFO,'RH7_ACCEPTED_POLICY');}
        else{require(Limits.getDmlStatements()==before);System.debug(LoggingLevel.INFO,'RH6_ACCEPTED_UNCHANGED');}
    }
    Boolean coreRows(){
        Integer prior=Limits.getDmlStatements();HR_InstallHandler.initialize(null);String nation=HR_VacationRuleService.primary();
        Map<String,HR_Vacation_Policy_Rule__c> bands=new Map<String,HR_Vacation_Policy_Rule__c>();for(SObject item:HR_VacationRuleService.rules(nation)){HR_Vacation_Policy_Rule__c rule=(HR_Vacation_Policy_Rule__c)item;bands.put(rule.HR_Key__c,rule);}
        for(HR_Vacation_Policy__mdt item:HR_Vacation_Policy__mdt.getAll().values()){if(item.Country_Code__c==nation && item.Is_Active__c){HR_Vacation_Policy_Rule__c rule=bands.get(nation+':'+String.valueOf(item.Min_Years__c.intValue()));require(rule!=null && rule.HR_Is_Active__c && rule.HR_Max_Years__c==item.Max_Years__c && rule.HR_Entitled_Days__c==item.Entitled_Days__c);}}
        String firstPolicy=prefix+'-POL-01',secondPolicy=prefix+'-POL-02';Set<String> names=new Set<String>{firstPolicy,secondPolicy};
        Map<String,Id> policies=new Map<String,Id>();for(SObject item:find('CorePolicyNames','names',names)){HR_Company_Policy__c policy=(HR_Company_Policy__c)item;require(!policies.containsKey(policy.Name) && policy.HR_Summary__c==sample && policy.HR_Version__c=='1' && policy.HR_Is_Active__c);policies.put(policy.Name,policy.Id);}
        if(policies.size()!=names.size()){List<SObject> files=find('DemoMedia','keys',new Set<String>{'HR_DemoCV'});require(files.size()==1);String data=EncodingUtil.base64Encode(((StaticResource)files[0]).Body);
            if(!policies.containsKey(firstPolicy)){policies.put(firstPolicy,HR_CompanyPolicyService.publish(firstPolicy,'1','Reglamento_Interior',true,sample,firstPolicy+'.pdf',data));}
            if(!policies.containsKey(secondPolicy)){policies.put(secondPolicy,HR_CompanyPolicyService.publish(secondPolicy,'1','Privacidad',true,sample,secondPolicy+'.pdf',data));}}
        require(HR_CompanyPolicyService.documents(policies.get(firstPolicy)).size()==1 && HR_CompanyPolicyService.documents(policies.get(secondPolicy)).size()==1);
        Map<String,Id> staff=new Map<String,Id>();for(SObject item:people){staff.put(((HR_Employee__c)item).HR_Employee_Code__c,item.Id);}
        Id firstEmployee=staff.get(employeeKeys[1]),secondEmployee=staff.get(employeeKeys[2]);String openKey=prefix+'-SR-01',letterKey=prefix+'-SR-02';Map<String,HR_Service_Request__c> casesFound=new Map<String,HR_Service_Request__c>();
        for(SObject item:HR_ServiceRequestService.window('CoreRequests',new Map<String,Object>{'ids'=>new Set<Id>{firstEmployee,secondEmployee}})){HR_Service_Request__c entry=(HR_Service_Request__c)item;if(entry.HR_Details__c==openKey || entry.HR_Details__c==letterKey){require(!casesFound.containsKey(entry.HR_Details__c));casesFound.put(entry.HR_Details__c,entry);}}
        String letter=HR_ServiceRequestService.state('letter');Id openId=casesFound.containsKey(openKey)?casesFound.get(openKey).Id:HR_ServiceRequestService.submit(firstEmployee,'Consulta_RH',openKey,null);
        Id letterId;if(!casesFound.containsKey(letterKey)){letterId=HR_ServiceRequestService.submit(secondEmployee,letter,letterKey,null);HR_ServiceRequestService.resolve(letterId,'yes',sample);}else{letterId=casesFound.get(letterKey).Id;}
        HR_Service_Request__c opened=HR_ServiceRequestService.byId(openId,false),approved=HR_ServiceRequestService.byId(letterId,false);
        require(opened.HR_Employee__c==firstEmployee && opened.HR_Request_Type__c=='Consulta_RH' && opened.HR_Status__c==HR_ServiceRequestService.state('open'));
        require(approved.HR_Employee__c==secondEmployee && approved.HR_Request_Type__c==letter && approved.HR_Status__c==HR_ServiceRequestService.state('yes') && approved.HR_Resolved_Date__c!=null);
        return Limits.getDmlStatements()>prior;
    }
    void createRows(){
        System.debug(LoggingLevel.INFO,'RH6_STAGE_STRUCTURE');String zoneName=cfg('DemoTZ'),domain=cfg('DemoDomain');Integer radius=HR_PayrollData.amount('DemoRadius');
        for(Integer index=0;index<siteNames.size();index++){sites.add(new HR_Branch__c(Name=siteNames[index],HR_Code__c=siteCodes[index],HR_City__c='Ciudad de México',HR_State__c='Ciudad de México',HR_Address__c='Centro de prácticas '+siteNames[index],HR_Timezone__c=zoneName,HR_Is_Active__c=true,HR_Geo_Location__Latitude__s=lats[index],HR_Geo_Location__Longitude__s=lons[index],HR_Geofence_Radius_Meters__c=radius));}HR_PayrollData.write(sites,true);
        for(Integer index=0;index<unitNames.size();index++){units.add(new HR_Department__c(Name=unitNames[index],HR_Code__c=unitKeys[index],HR_Branch__c=sites[unitSites[index]].Id,HR_Location__c=siteNames[unitSites[index]]));}HR_PayrollData.write(units,true);
        Integer margin=HR_PayrollData.amount('DemoBandMargin');for(Integer index=0;index<jobNames.size();index++){jobs.add(new HR_Position__c(Name=jobNames[index],HR_Code__c=jobKeys[index],HR_Department__c=units[jobUnits[index]].Id,HR_Min_Salary__c=salaries[index]-margin,HR_Max_Salary__c=salaries[index]+margin,HR_Is_Active__c=true));}HR_PayrollData.write(jobs,true);
        String workdays=cfg('DemoWorkdays');for(Integer index=0;index<shiftNames.size();index++){shifts.add(new HR_Shift__c(Name=shiftNames[index],HR_Start_Time__c=Time.newInstance(hours[index*2],0,0,0),HR_End_Time__c=Time.newInstance(hours[index*2+1],0,0,0),HR_Work_Days__c=workdays,HR_Tolerance_Minutes__c=0));}HR_PayrollData.write(shifts,true);
        System.debug(LoggingLevel.INFO,'RH6_STAGE_EMPLOYEES');String frequency=cfg('DemoFrequency');
        for(Integer index=0;index<first.size();index++){Integer unit=jobUnits[index];people.add(new HR_Employee__c(HR_Employee_Code__c=employeeKeys[index],HR_First_Name__c=first[index],HR_Last_Name__c=last[index],HR_Email__c=employeeKeys[index]+'@'+domain,HR_Branch__c=sites[unitSites[unit]].Id,HR_Department__c=units[unit].Id,HR_Position__c=jobs[index].Id,HR_Shift__c=shifts[Math.mod(index,2)].Id,HR_User__c=index==0?actor:null,HR_Hire_Date__c=today.addYears(-2),HR_Current_Salary__c=salaries[index],HR_Payment_Frequency__c=frequency,HR_Status__c=active));}HR_PayrollData.write(people,true);
        List<SObject> structure=new List<SObject>();for(Integer index=1;index<people.size();index++){structure.add(new HR_Employee__c(Id=people[index].Id,HR_Manager__c=people[bosses[index]].Id));}HR_PayrollData.write(structure,false);
        HR_PayrollData.write(new List<SObject>{new HR_Branch__c(Id=sites[0].Id,HR_Manager__c=people[0].Id),new HR_Branch__c(Id=sites[1].Id,HR_Manager__c=people[2].Id)},false);
        Map<Id,String> assignments=new Map<Id,String>();for(Integer index=0;index<people.size();index++){assignments.put(people[index].Id,demoPins[index]);}HR_PinService.resetDemoPins(assignments);
        System.debug(LoggingLevel.INFO,'RH6_STAGE_CONTRACTS');List<SObject> contracts=new List<SObject>(),balances=new List<SObject>(),marks=new List<SObject>();String contractKind=cfg('DemoContractKind');Integer credit=HR_PayrollData.amount('DemoCredit');Date workDay=today.addDays(-1);
        TimeZone zone=TimeZone.getTimeZone(zoneName);String onTime=cfg('AttendanceOnTime'),late=cfg('AttendanceLate'),origin=cfg('AttendanceSource');
        for(Integer index=0;index<people.size();index++){Id employee=people[index].Id;contracts.add(new HR_Contract__c(HR_Employee__c=employee,HR_Contract_Type__c=contractKind,HR_Start_Date__c=today.addYears(-1),HR_Base_Salary__c=salaries[index],HR_Notes__c=sample));
            balances.add(new HR_Vacation_Balance__c(HR_Employee__c=employee,HR_Key__c=HR_Operations.key(employee,today.year()),HR_Period_Year__c=today.year(),HR_Entitled_Days__c=credit,HR_Taken_Days__c=index==3?1:0,HR_Expiration_Date__c=Date.newInstance(today.year()+1,1,1).addDays(-1)));
            Integer slot=Math.mod(index,2)*2;Datetime wall=Datetime.newInstanceGMT(workDay,Time.newInstance(hours[slot],0,0,0));Datetime utc=wall.addSeconds(-zone.getOffset(wall)/1000);
            marks.add(new HR_Attendance_Log__c(HR_Employee__c=employee,HR_Key__c=HR_Operations.key(employee,workDay),HR_Date__c=workDay,HR_Check_In__c=index==4?utc.addMinutes(10):utc,HR_Check_Out__c=utc.addHours(hours[slot+1]-hours[slot]),HR_Status__c=index==4?late:onTime,HR_Source__c=origin));}
        HR_PayrollData.write(contracts,true);List<SObject> activations=new List<SObject>(),signatures=new List<SObject>();String contractActive=cfg('ContractActive'),signed=cfg('ContractSigned');
        for(Integer index=0;index<contracts.size();index++){if(index<4){activations.add(new HR_Contract__c(Id=contracts[index].Id,HR_Status__c=contractActive));}if(index<2){signatures.add(new HR_Contract__c(Id=contracts[index].Id,HR_Status__c=signed));}}
        HR_PayrollData.write(activations,false);HR_PayrollData.write(signatures,false);HR_PayrollData.write(balances,true);HR_Operations.saveAll(marks,System.Label.HR_ASI_ERR_MARK);
        System.debug(LoggingLevel.INFO,'RH6_STAGE_LEAVES');String vacation=cfg('VacationKind');require(HR_PinService.verify(people[3].Id,demoPins[3]));
        HR_Leave_Request__c record=new HR_Leave_Request__c(HR_Demo_Key__c=approvedKey,HR_Employee__c=people[3].Id,HR_Leave_Type__c=vacation,HR_Start_Date__c=today,HR_End_Date__c=today,HR_Total_Days__c=1,HR_Status__c=cfg('ApprovedStage'),HR_Requested_By__c=actor,HR_Verified_By_PIN__c=true,HR_PIN_Verified_At__c=System.now(),HR_Notification_Sent__c=false,HR_Comments__c=sample);
        HR_Operations.save(record,System.Label.HR_VAC_ERR_BALANCE);HR_PayrollData.evidence(record,'AuditCreate');
        Id pending=HR_VacationService.requestVerified(people[4].Id,demoPins[4],today,today,vacation,sample);require(pending!=null);HR_Operations.save(new HR_Leave_Request__c(Id=pending,HR_Demo_Key__c=pendingKey),System.Label.HR_VAC_ERR_BALANCE);
        periods.add(new HR_Payroll_Period__c(Name=periodName,HR_Frequency__c=frequency,HR_Country_Code__c=cfg('AnnualCountry'),HR_Start_Date__c=workDay,HR_End_Date__c=today,HR_Payment_Date__c=today,HR_Status__c=cfg('PayOpen')));HR_PayrollData.write(periods,true);
        System.debug(LoggingLevel.INFO,'RH6_STAGE_RECRUITMENT');String open=cfg('VacancyOpen');for(Integer index=0;index<openingNames.size();index++){Integer job=index==0?3:4;vacancies.add(new HR_Job_Requisition__c(Name=openingNames[index],HR_Position__c=jobs[job].Id,HR_Department__c=units[jobUnits[job]].Id,HR_Branch__c=sites[index].Id,HR_Hiring_Manager__c=actor,HR_Status__c=open,HR_Openings__c=1,HR_Salary_Min__c=salaries[job]-margin,HR_Salary_Max__c=salaries[job]+margin));}HR_PayrollData.write(vacancies,true);
        for(Integer index=0;index<candidateNames.size();index++){candidates.add(new HR_Candidate__c(HR_Full_Name__c=candidateNames[index],HR_Email__c=emails[index],HR_Source__c=sample));}HR_PayrollData.write(candidates,true);
        List<SObject> applications=new List<SObject>();for(Integer index=0;index<candidates.size();index++){applications.add(new HR_Application__c(HR_Job_Requisition__c=vacancies[Math.mod(index,2)].Id,HR_Candidate__c=candidates[index].Id,HR_Stage__c=stages[index]));}HR_PayrollData.write(applications,true);
        System.debug(LoggingLevel.INFO,'RH6_STAGE_TALENT');Integer capacity=HR_PayrollData.amount('DemoCourseCapacity');for(String name:courseNames){courses.add(new HR_Training_Course__c(Name=name,HR_Status__c=published,HR_Start_Date__c=today,HR_Max_Capacity__c=capacity,HR_Provider__c=unitNames[1],HR_Instructor__c=first[1]+' '+last[1]));}HR_PayrollData.write(courses,true);
        List<SObject> enrollments=new List<SObject>();String enrolled=cfg('TrainingEnrolled'),learning=cfg('EnrollmentRunning');for(Integer index=0;index<courses.size();index++){Id employee=people[index==0?0:index+2].Id;enrollments.add(new HR_Course_Enrollment__c(HR_Employee__c=employee,HR_Training_Course__c=courses[index].Id,HR_Key__c=HR_Operations.key(employee,courses[index].Id),HR_Status__c=index==0?learning:enrolled));}HR_Operations.saveAll(enrollments,System.Label.HR_CAP_ERR_ENROLL);
        String perspective=cfg('DemoPerspective'),goal=cfg('DemoGoal');HR_TalentService.saveReview(new HR_Performance_Review__c(HR_Employee__c=people[1].Id,HR_Cycle_Name__c=cycles[0],HR_Review_Type__c=perspective,HR_Overall_Score__c=scores[0],HR_Period_Start__c=today.addMonths(-1),HR_Period_End__c=today),new List<String>{goal},true);
        HR_TalentService.saveReview(new HR_Performance_Review__c(HR_Employee__c=people[4].Id,HR_Cycle_Name__c=cycles[1],HR_Review_Type__c=perspective,HR_Overall_Score__c=scores[1],HR_Period_Start__c=today.addMonths(-1),HR_Period_End__c=today),new List<String>{goal},false);
        System.debug(LoggingLevel.INFO,'RH6_STAGE_MEDIA');List<SObject> media=find('DemoMedia','keys',new Set<String>{'HR_DemoPortrait','HR_DemoCV'});Map<String,Blob> bytes=new Map<String,Blob>();for(SObject row:media){StaticResource asset=(StaticResource)row;bytes.put(asset.Name,asset.Body);}require(bytes.size()==2);
        HR_EmployeeFiles.uploadPhoto(people[0].Id,'EV.png',EncodingUtil.base64Encode(bytes.get('HR_DemoPortrait')));HR_EmployeeFiles.upload(contracts[0].Id,'Constancia','Muestra.pdf',EncodingUtil.base64Encode(bytes.get('HR_DemoCV')));
        HR_PayrollData.write(new List<SObject>{new ContentVersion(Title='CV de muestra',PathOnClient='CV.pdf',FirstPublishLocationId=candidates[0].Id,VersionData=bytes.get('HR_DemoCV'),SharingPrivacy='P')},true);
    }
    void verifyRows(){
        System.debug(LoggingLevel.INFO,'RH6_STAGE_VERIFY');require(sites.size()==2 && units.size()==4 && jobs.size()==6 && shifts.size()==2 && people.size()==6 && periods.size()==1 && vacancies.size()==2 && candidates.size()==3 && courses.size()==3 && linked.size()==1);
        Map<String,HR_Employee__c> staff=new Map<String,HR_Employee__c>();for(SObject row:people){HR_Employee__c emp=(HR_Employee__c)row;staff.put(emp.HR_Employee_Code__c,emp);}require(staff.keySet()==new Set<String>(employeeKeys));require(!linked.isEmpty() && linked[0].Id==staff.get(employeeKeys[0]).Id && staff.get(employeeKeys[0]).HR_Photo_File_Id__c!=null);
        for(Integer index=0;index<employeeKeys.size();index++){HR_Employee__c emp=staff.get(employeeKeys[index]);Id manager=bosses[index]<0?null:staff.get(employeeKeys[bosses[index]]).Id;require(emp.HR_Manager__c==manager && emp.HR_User__c==(index==0?actor:null) && ids(sites).contains(emp.HR_Branch__c) && ids(units).contains(emp.HR_Department__c) && ids(jobs).contains(emp.HR_Position__c) && ids(shifts).contains(emp.HR_Shift__c));}
        Map<Id,String> assignments=new Map<Id,String>();for(Integer index=0;index<employeeKeys.size();index++){assignments.put(staff.get(employeeKeys[index]).Id,demoPins[index]);}String issue=HR_PinService.demoRouteIssue(assignments);if(issue!=null){stop(issue);}
        for(SObject row:sites){HR_Branch__c site=(HR_Branch__c)row;require(site.HR_Is_Active__c && site.HR_Geo_Location__Latitude__s!=null && site.HR_Geo_Location__Longitude__s!=null && site.HR_Geofence_Radius_Meters__c==HR_PayrollData.amount('DemoRadius'));}
        for(SObject row:units){require(ids(sites).contains(((HR_Department__c)row).HR_Branch__c));}for(SObject row:jobs){HR_Position__c job=(HR_Position__c)row;require(job.HR_Min_Salary__c>0 && job.HR_Max_Salary__c>=job.HR_Min_Salary__c);}
        Set<Id> staffIds=ids(people);List<SObject> contracts=find('DemoContracts','ids',staffIds);Set<String> contractStates=new Set<String>();for(SObject row:contracts){contractStates.add(((HR_Contract__c)row).HR_Status__c);}require(contracts.size()==6 && contractStates==new Set<String>{cfg('ContractDraft'),cfg('ContractActive'),cfg('ContractSigned')});
        HR_CompanyPolicyService.verifyBeneficiaries(staffIds);
        require(find('SeedBalancesByStaff','ids',staffIds).size()==6 && !periods.isEmpty());HR_Payroll_Period__c period=(HR_Payroll_Period__c)periods[0];require(period.HR_Status__c==cfg('PayOpen'));
        Set<String> markKeys=new Set<String>();for(Id emp:staffIds){markKeys.add(HR_Operations.key(emp,period.HR_Start_Date__c));}List<SObject> marks=find('DemoMarks','keys',markKeys);require(marks.size()==6);for(SObject row:marks){HR_Attendance_Log__c mark=(HR_Attendance_Log__c)row;require(mark.HR_Check_In__c!=null && mark.HR_Check_Out__c>mark.HR_Check_In__c);}
        List<SObject> leaves=find('DemoLeaves','keys',new Set<String>{approvedKey,pendingKey});require(leaves.size()==2);String approved=cfg('ApprovedStage'),lead=cfg('ManagerStage'),hr=cfg('HrStage');
        for(SObject row:leaves){HR_Leave_Request__c leave=(HR_Leave_Request__c)row;require(leave.HR_Verified_By_PIN__c && leave.HR_PIN_Verified_At__c!=null && leave.HR_Requested_By__c==actor && (leave.HR_Demo_Key__c==approvedKey?leave.HR_Status__c==approved:new Set<String>{lead,hr}.contains(leave.HR_Status__c)));}
        List<SObject> applications=find('DemoApplications','ids',ids(vacancies));Set<String> stagesFound=new Set<String>();for(SObject row:applications){stagesFound.add(((HR_Application__c)row).HR_Stage__c);}require(applications.size()==3 && stagesFound==new Set<String>(stages));
        for(SObject row:vacancies){require(((HR_Job_Requisition__c)row).HR_Status__c==cfg('VacancyOpen'));}for(SObject row:courses){HR_Training_Course__c course=(HR_Training_Course__c)row;require(course.HR_Status__c==published && course.HR_Enrollment_Count__c>=1);}
        require(find('DemoReviews','keys',cycles).size()==2 && find('DemoEnrollments','ids',staffIds).size()==3);
    }
}
new ExecutiveFixture().run();