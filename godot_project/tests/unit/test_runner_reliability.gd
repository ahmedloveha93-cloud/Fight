class_name TestRunnerReliability
extends RefCounted

## Negative reliability tests verifying that the test runner evaluator NEVER allows
## empty dicts, null results, UNKNOWN status, or zero-test runs to exit 0 or report PASSED.

const EvaluatorScript = preload("res://tests/runner_evaluator.gd")


static func run_all() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_empty_dictionary_forces_fail())
	results.append(_test_unknown_status_forces_fail())
	results.append(_test_null_and_mixed_invalid_results_force_fail())
	results.append(_test_empty_suite_forces_fail())
	return results


static func _test_empty_dictionary_forces_fail() -> Dictionary:
	var test_name: String = "Negative check: empty test dictionary forces FAILED and non-zero exit"
	var eval: Dictionary = EvaluatorScript.evaluate_results([
		{"name": "Healthy test", "category": "unit", "status": "PASSED", "reason": ""},
		{}
	])
	if eval["exit_code"] == 0 or eval["overall_status"] != "FAILED":
		return _fail(test_name, "Empty dict was not rejected (exit_code=%s, status=%s)." % [
			str(eval["exit_code"]), str(eval["overall_status"])
		])
	if eval["passed"] != 1 or eval["failed"] != 1 or eval["total_executed"] != 2:
		return _fail(test_name, "Counts mismatch on empty dict input: %s" % str(eval))
	return _pass(test_name)


static func _test_unknown_status_forces_fail() -> Dictionary:
	var test_name: String = "Negative check: UNKNOWN status forces FAILED and non-zero exit"
	var eval: Dictionary = EvaluatorScript.evaluate_results([
		{"name": "Passed A", "category": "unit", "status": "PASSED", "reason": ""},
		{"name": "Corrupt B", "category": "unit", "status": "UNKNOWN", "reason": ""}
	])
	if eval["exit_code"] == 0 or eval["overall_status"] != "FAILED":
		return _fail(test_name, "UNKNOWN status allowed success (exit_code=%s, status=%s)." % [
			str(eval["exit_code"]), str(eval["overall_status"])
		])
	if eval["passed"] + eval["failed"] != eval["total_executed"] or eval["failed"] != 1:
		return _fail(test_name, "Counts inconsistent for UNKNOWN input: %s" % str(eval))
	return _pass(test_name)


static func _test_null_and_mixed_invalid_results_force_fail() -> Dictionary:
	var test_name: String = "Negative check: null and non-PASSED statuses force FAILED"
	var eval: Dictionary = EvaluatorScript.evaluate_results([
		null,
		{"name": "Skipped C", "category": "unit", "status": "SKIPPED", "reason": ""},
		{"name": "Passed D", "category": "unit", "status": "PASSED", "reason": ""}
	])
	if eval["exit_code"] == 0 or eval["overall_status"] != "FAILED":
		return _fail(test_name, "Invalid statuses did not fail suite.")
	if eval["passed"] != 1 or eval["failed"] != 2 or eval["total_executed"] != 3:
		return _fail(test_name, "Expected passed=1, failed=2, total=3; got %s" % str(eval))
	return _pass(test_name)


static func _test_empty_suite_forces_fail() -> Dictionary:
	var test_name: String = "Negative check: empty test list forces FAILED and non-zero exit"
	var eval: Dictionary = EvaluatorScript.evaluate_results([])
	if eval["exit_code"] == 0 or eval["overall_status"] != "FAILED" or eval["failed"] < 1:
		return _fail(test_name, "Empty test list must fail: %s" % str(eval))
	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "runner_reliability", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "runner_reliability", "status": "FAILED", "reason": reason}
