class_name TestRunnerEvaluator
extends RefCounted

## Single source of truth for strict test result normalization, counting, and pass/fail status.
## Rule: ONLY "PASSED" with a non-empty test name counts as passed.
## Empty dicts, null entries, "UNKNOWN", or any non-"PASSED" status ALWAYS fail the suite.


static func evaluate_results(raw_results: Array) -> Dictionary:
	var normalized: Array[Dictionary] = []
	var passed_count: int = 0
	var failed_count: int = 0

	if raw_results.is_empty():
		failed_count = 1
		normalized.append({
			"name": "Suite Execution Check",
			"category": "runner",
			"status": "FAILED",
			"reason": "No test results were produced (total_executed = 0)."
		})
	else:
		for raw_item in raw_results:
			var entry: Dictionary = _normalize_entry(raw_item)
			normalized.append(entry)
			if entry["status"] == "PASSED":
				passed_count += 1
			else:
				failed_count += 1

	var total_executed: int = normalized.size()
	var counts_consistent: bool = (passed_count + failed_count == total_executed)
	var all_passed: bool = (total_executed > 0 and failed_count == 0 and passed_count == total_executed and counts_consistent)

	return {
		"results": normalized,
		"total_executed": total_executed,
		"passed": passed_count,
		"failed": failed_count,
		"overall_status": "PASSED" if all_passed else "FAILED",
		"exit_code": 0 if all_passed else 1
	}


static func _normalize_entry(raw_item: Variant) -> Dictionary:
	if raw_item == null or not (raw_item is Dictionary):
		return {
			"name": "<invalid_non_dictionary_result>",
			"category": "runner_validation",
			"status": "FAILED",
			"reason": "Test returned null or non-Dictionary result (%s)." % typeof(raw_item)
		}

	var dict_item: Dictionary = raw_item as Dictionary
	if dict_item.is_empty():
		return {
			"name": "<empty_test_result>",
			"category": "runner_validation",
			"status": "FAILED",
			"reason": "Test returned an empty Dictionary (likely caused by a GDScript runtime error)."
		}

	var raw_name: String = str(dict_item.get("name", "")).strip_edges()
	var raw_category: String = str(dict_item.get("category", "general")).strip_edges()
	if raw_category.is_empty():
		raw_category = "general"
	var raw_status: String = str(dict_item.get("status", "")).strip_edges()
	var raw_reason: String = str(dict_item.get("reason", "")).strip_edges()

	if raw_name.is_empty():
		return {
			"name": "<missing_test_name>",
			"category": raw_category,
			"status": "FAILED",
			"reason": "Test result omitted test name (raw_status='%s')." % raw_status
		}

	if raw_status == "PASSED":
		return {
			"name": raw_name,
			"category": raw_category,
			"status": "PASSED",
			"reason": raw_reason
		}

	if raw_status == "FAILED":
		return {
			"name": raw_name,
			"category": raw_category,
			"status": "FAILED",
			"reason": raw_reason if not raw_reason.is_empty() else "Test failed without a detailed reason."
		}

	var status_label: String = raw_status if not raw_status.is_empty() else "<empty>"
	var invalid_reason: String = "Invalid or unverified test status '%s' treated as FAILED." % status_label
	if not raw_reason.is_empty():
		invalid_reason += " Original reason: " + raw_reason

	return {
		"name": raw_name,
		"category": raw_category,
		"status": "FAILED",
		"reason": invalid_reason
	}
