public with sharing class HR_DirectoryController {
    @AuraEnabled(cacheable=true)
    public static List<SObject> search(String surname, Id departmentId) {
        String prefix = String.isBlank(surname) ? '' : surname.trim();
        prefix = prefix.replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_') + '%';
        return read(departmentId == null ? 'Directory' : 'DirectoryDepartment',
            new Map<String,Object>{'prefix' => prefix, 'departmentId' => departmentId});
    }

    @AuraEnabled(cacheable=true)
    public static List<SObject> chart() {
        return read('OrgChart', null);
    }

    private static List<SObject> read(String plan, Map<String,Object> bindings) {
        try {
            return HR_DynamicSelector.executeQuery(plan, bindings);
        } catch (HR_Exception failure) {
            throw new AuraHandledException(System.Label.HR_EMP_ERR_DIRECTORY);
        }
    }
}