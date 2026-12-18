@isTest private with sharing class HR_EmployeeFiles_Test {
    @isTest static void photoFollowsEmployeeButOfficialDocumentDoesNot(){
        User actor=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(actor,'HR_Empleado_PS');Id employee,official,photo,contractId;
        System.runAs(new User(Id=UserInfo.getUserId())){HR_Employee__c person=HR_TestDataFactory.activeEmployee(actor.Id,null,actor.Id);employee=person.Id;
            HR_Contract__c contract=HR_TestDataFactory.contract(employee);HR_TestDataFactory.persist(new List<SObject>{contract});contractId=contract.Id;
            String tinyPng='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9WlB6kQAAAAASUVORK5CYII=';
            String path=HR_EmployeeFiles.uploadPhoto(employee,'portrait.png',tinyPng);List<SObject> staff=HR_DynamicSelector.executeQuery('OperationEmployee',new Map<String,Object>{'employeeId'=>employee});Assert.isFalse(staff.isEmpty());
            photo=(Id)((HR_Employee__c)staff[0]).HR_Photo_File_Id__c;Assert.areEqual(HR_ConfigService.getText('PdfDownloadPath')+photo,path);
            String pdf=EncodingUtil.base64Encode(Blob.valueOf('%PDF-1.4\nsynthetic\n%%EOF'));HR_EmployeeFiles.upload(employee,'INE','identidad.pdf',pdf);HR_EmployeeFiles.upload(contractId,'Contrato','laboral.pdf',pdf);
            List<Map<String,Object>> found=HR_EmployeeFiles.documents(employee,'INE');Assert.areEqual(1,found.size());Assert.isFalse(found.isEmpty());official=(Id)((String)found[0].get('url')).substringAfterLast('/');
            Assert.areEqual(2,HR_EmployeeFiles.documents(employee,null).size());Assert.areEqual(1,HR_EmployeeFiles.documents(contractId,'Contrato').size());Assert.isTrue(HR_EmployeeFiles.documents(contractId,'INE').isEmpty());
            try{HR_EmployeeFiles.uploadPhoto(employee,'bad.jpg',pdf);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_EMP_ERR_FILE,failure.getMessage());}
            try{HR_EmployeeFiles.upload(employee,'INVALID','ok.pdf',pdf);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_EMP_ERR_FILE,failure.getMessage());}
            Assert.isTrue((Integer)HR_EmployeeFiles.settings().get('max')>(Integer)HR_EmployeeFiles.settings().get('photoMax'));
        }
        System.runAs(actor){Assert.isTrue(HR_EmployeeFiles.documents(employee,null).isEmpty());List<SObject> files=HR_DynamicSelector.executeQuery('EnterpriseFiles',new Map<String,Object>{'ids'=>new Set<Id>{official,photo}});
            Assert.areEqual(new Set<Id>{photo},new Map<Id,SObject>(files).keySet());try{HR_EmployeeFiles.uploadPhoto(employee,'f.png','');Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_EMP_ERR_FILE,failure.getMessage());}}
    }
}