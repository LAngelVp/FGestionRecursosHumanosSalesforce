public interface HR_IPayrollCalculator extends HR_IRuntimeHandler {
    Decimal calculate(Decimal taxableBase, HR_Payroll_Rule__mdt rule);
}