public with sharing class HR_Exception extends Exception {
    public static HR_Exception invalidConfig() {
        return new HR_Exception(System.Label.HR_GEN_ERR_CONFIG);
    }
}