class_name AdvisorState
extends RefCounted
## One advisor's persisted state: mood, loyalty, agenda, the problems it watches,
## whether it has been fired, and the proposal it is pushing (if any).
var advisor: int = 0
var loyalty: float = 70.0
var dismissed: bool = false
var proposals_enabled: bool = true
var last_proposal_month: int = 0
var proposal: Dictionary = {}
var problems: Array[Problem] = []
