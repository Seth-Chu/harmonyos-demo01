/**
 * RuleEngine.ets
 * M1 纯函数规则引擎：零系统依赖、零装饰器、不改入参、不取时间、不取随机数。
 *
 * 冲突裁决策略 PRIORITY_FIRST：
 *   仅 enabled 且全部条件通过者命中 → 展开动作候选 →
 *   sortCandidates 按 priority DESC / ruleId ASC / actionIndex ASC 排序并对全量候选从 1 赋 seq →
 *   resolveConflicts 同 deviceId 只保留首个 winner，其余 SUPPRESSED →
 *   winner 同态 NO_CHANGE，异态 APPLY 并产生 DeviceChange。
 * 严禁后写覆盖；sortCandidates 是全工程唯一赋 seq 的地方，resolveConflicts 只读 seq 不重排。
 */

import {
  ActionCandidate,
  Condition,
  ConditionTrace,
  DeviceChange,
  DeviceStateMap,
  EnvironmentSnapshot,
  EvaluateInput,
  EvaluationResult,
  ExecutionRecord,
  LogEntry,
  LogStatus,
  Rule,
  ValidationResult,
  cloneDevices,
  cloneEnvironment,
  cloneRules,
  createEmptyRecord,
  isFiniteNumber,
  isValidCompareOp,
  isValidEnvField,
  isValidEnvironment,
  readEnvValue,
  validateRuleFields
} from '../model/Models';

export class RuleEngine {
  /**
   * 评估主入口。非法快照返回 rejected=true 的空记录，且不改动设备。
   */
  evaluate(input: EvaluateInput): EvaluationResult {
    const snapshot: EnvironmentSnapshot = cloneEnvironment(input.snapshot);
    const nextDevices: DeviceStateMap = cloneDevices(input.devices);
    const rules: Rule[] = cloneRules(input.rules);

    if (!isValidEnvironment(snapshot)) {
      const rejected: EvaluationResult = {
        record: createEmptyRecord(input.sceneId, input.now, input.recordId, snapshot),
        nextDevices: nextDevices,
        matchedRuleIds: [],
        rejected: true
      };
      return rejected;
    }

    // 1) 条件追踪：仅覆盖 enabled 规则（Q7），含未通过项。
    const conditionTraces: ConditionTrace[] = [];
    for (let i = 0; i < rules.length; i++) {
      if (rules[i].enabled) {
        const traces: ConditionTrace[] = this.traceConditions(rules[i], snapshot);
        for (let j = 0; j < traces.length; j++) {
          conditionTraces.push(traces[j]);
        }
      }
    }

    // 2) 命中：仅 enabled 且全部条件通过。
    const matched: Rule[] = [];
    for (let i = 0; i < rules.length; i++) {
      const rule: Rule = rules[i];
      if (!rule.enabled || rule.conditions.length === 0) {
        continue;
      }
      let allPassed: boolean = true;
      for (let j = 0; j < rule.conditions.length; j++) {
        if (!this.compareCondition(rule.conditions[j], snapshot)) {
          allPassed = false;
          break;
        }
      }
      if (allPassed) {
        matched.push(rule);
      }
    }

    // Q10：matchedRuleIds 统一 priority DESC → ruleId ASC。
    matched.sort((a: Rule, b: Rule): number => {
      if (a.priority !== b.priority) {
        return b.priority - a.priority;
      }
      if (a.id < b.id) {
        return -1;
      }
      if (a.id > b.id) {
        return 1;
      }
      return 0;
    });

    const matchedRuleIds: string[] = [];
    for (let i = 0; i < matched.length; i++) {
      matchedRuleIds.push(matched[i].id);
    }

    // 3) 展开动作候选，seq 先置 0，由 sortCandidates 统一赋值。
    const candidates: ActionCandidate[] = [];
    for (let i = 0; i < matched.length; i++) {
      const rule: Rule = matched[i];
      for (let j = 0; j < rule.actions.length; j++) {
        const candidate: ActionCandidate = {
          ruleId: rule.id,
          ruleName: rule.name,
          priority: rule.priority,
          actionIndex: j,
          deviceId: rule.actions[j].deviceId,
          targetState: rule.actions[j].targetState,
          seq: 0
        };
        candidates.push(candidate);
      }
    }

    // 4) 唯一赋 seq 处。
    const sorted: ActionCandidate[] = this.sortCandidates(candidates);

    // 5) 只读 seq 裁决，产出按 seq 升序的日志条目。
    const entries: LogEntry[] = this.resolveConflicts(sorted, nextDevices);

    // 6) 仅 APPLY 落盘设备变化，按 seq 升序形成 executionOrder。
    const deviceChanges: DeviceChange[] = [];
    const executionOrder: number[] = [];
    let conflictCount: number = 0;
    for (let i = 0; i < entries.length; i++) {
      const entry: LogEntry = entries[i];
      if (entry.status === 'APPLY') {
        nextDevices[entry.deviceId] = entry.toState;
        const change: DeviceChange = {
          deviceId: entry.deviceId,
          fromState: entry.fromState,
          toState: entry.toState,
          ruleId: entry.ruleId,
          seq: entry.seq
        };
        deviceChanges.push(change);
        executionOrder.push(entry.seq);
      } else if (entry.status === 'SUPPRESSED') {
        conflictCount += 1;
      }
    }
    executionOrder.sort((a: number, b: number): number => a - b);

    const record: ExecutionRecord = {
      id: input.recordId,
      timestamp: input.now,
      sceneId: input.sceneId,
      snapshot: snapshot,
      matchedRuleIds: matchedRuleIds,
      conditionTraces: conditionTraces,
      entries: entries,
      deviceChanges: deviceChanges,
      executionOrder: executionOrder,
      conflictCount: conflictCount
    };

    const result: EvaluationResult = {
      record: record,
      nextDevices: nextDevices,
      matchedRuleIds: matchedRuleIds,
      rejected: false
    };
    return result;
  }

  /**
   * 单条件比较。GT/GTE/LT/LTE/EQ；>= 含等号，< 不含等号。
   */
  compareCondition(condition: Condition, snapshot: EnvironmentSnapshot): boolean {
    if (!isValidEnvField(condition.field) || !isValidCompareOp(condition.op) ||
        !isFiniteNumber(condition.threshold)) {
      return false;
    }
    const actual: number = readEnvValue(snapshot, condition.field);
    const threshold: number = condition.threshold;
    if (condition.op === 'GT') {
      return actual > threshold;
    }
    if (condition.op === 'GTE') {
      return actual >= threshold;
    }
    if (condition.op === 'LT') {
      return actual < threshold;
    }
    if (condition.op === 'LTE') {
      return actual <= threshold;
    }
    if (condition.op === 'EQ') {
      return actual === threshold;
    }
    return false;
  }

  /** 为单条规则生成条件追踪（含未通过项）。 */
  traceConditions(rule: Rule, snapshot: EnvironmentSnapshot): ConditionTrace[] {
    const traces: ConditionTrace[] = [];
    for (let i = 0; i < rule.conditions.length; i++) {
      const condition: Condition = rule.conditions[i];
      const trace: ConditionTrace = {
        ruleId: rule.id,
        field: condition.field,
        op: condition.op,
        threshold: condition.threshold,
        actual: readEnvValue(snapshot, condition.field),
        passed: this.compareCondition(condition, snapshot)
      };
      traces.push(trace);
    }
    return traces;
  }

  /**
   * 全工程唯一赋 seq 处：排序后对全量候选（含后续 SUPPRESSED / NO_CHANGE）从 1 连续赋值。
   * 不修改入参，返回全新的候选数组。
   */
  sortCandidates(candidates: ActionCandidate[]): ActionCandidate[] {
    const copies: ActionCandidate[] = [];
    for (let i = 0; i < candidates.length; i++) {
      const c: ActionCandidate = candidates[i];
      const copy: ActionCandidate = {
        ruleId: c.ruleId,
        ruleName: c.ruleName,
        priority: c.priority,
        actionIndex: c.actionIndex,
        deviceId: c.deviceId,
        targetState: c.targetState,
        seq: 0
      };
      copies.push(copy);
    }
    copies.sort((a: ActionCandidate, b: ActionCandidate): number => {
      if (a.priority !== b.priority) {
        return b.priority - a.priority;
      }
      if (a.ruleId !== b.ruleId) {
        return a.ruleId < b.ruleId ? -1 : 1;
      }
      return a.actionIndex - b.actionIndex;
    });
    for (let i = 0; i < copies.length; i++) {
      copies[i].seq = i + 1;
    }
    return copies;
  }

  /**
   * 冲突裁决：只读 sorted 的 seq，不重排、不改入参。
   * 同一 deviceId 首个候选为 winner；其余 SUPPRESSED 并记 suppressedByRuleId / reason。
   */
  resolveConflicts(sorted: ActionCandidate[], devices: DeviceStateMap): LogEntry[] {
    const entries: LogEntry[] = [];
    const winnerByDevice: Record<string, string> = {};
    const winnerPriorityByDevice: Record<string, number> = {};

    for (let i = 0; i < sorted.length; i++) {
      const c: ActionCandidate = sorted[i];
      const current: string | undefined = devices[c.deviceId];
      const fromState: string = current === undefined ? '' : current;
      const winnerRuleId: string | undefined = winnerByDevice[c.deviceId];
      let status: LogStatus = 'APPLY';
      let toState: string = c.targetState;
      let suppressedByRuleId: string = '';
      let reason: string = '按优先级裁决胜出，执行设备动作';

      if (winnerRuleId !== undefined) {
        status = 'SUPPRESSED';
        toState = fromState;
        suppressedByRuleId = winnerRuleId;
        reason = '同设备冲突，' + winnerRuleId + '(' + winnerPriorityByDevice[c.deviceId] +
                 ') 优先于 ' + c.ruleId + '(' + c.priority + ')';
      } else {
        winnerByDevice[c.deviceId] = c.ruleId;
        winnerPriorityByDevice[c.deviceId] = c.priority;
        if (fromState === c.targetState) {
          status = 'NO_CHANGE';
          toState = fromState;
          reason = '目标状态与当前状态一致，无需变更';
        }
      }

      const entry: LogEntry = {
        seq: c.seq,
        ruleId: c.ruleId,
        ruleName: c.ruleName,
        priority: c.priority,
        actionIndex: c.actionIndex,
        deviceId: c.deviceId,
        targetState: c.targetState,
        fromState: fromState,
        toState: toState,
        status: status,
        suppressedByRuleId: suppressedByRuleId,
        reason: reason
      };
      entries.push(entry);
    }
    return entries;
  }

  /** 规则校验（5.2）。errors 逐条给出可读原因。 */
  validateRule(rule: Rule): ValidationResult {
    const errors: string[] = validateRuleFields(rule);
    const result: ValidationResult = {
      valid: errors.length === 0,
      errors: errors
    };
    return result;
  }
}
