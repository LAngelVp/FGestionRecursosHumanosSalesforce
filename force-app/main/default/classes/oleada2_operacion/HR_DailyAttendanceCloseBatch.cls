public with sharing class HR_DailyAttendanceCloseBatch implements Database.Batchable<SObject>,Schedulable {
    private HR_AttendanceCloseBatch engine=new HR_AttendanceCloseBatch();
    public Iterable<SObject> start(Database.BatchableContext context){return engine.start(context);}
    public void execute(Database.BatchableContext context,List<SObject> scope){engine.execute(context,scope);}
    public void finish(Database.BatchableContext context){engine.finish(context);}
    public void execute(SchedulableContext context){HR_AttendanceCloseBatch.closeNow();}
}