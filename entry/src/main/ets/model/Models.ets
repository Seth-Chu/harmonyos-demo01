/**
 * Models.ets
 * M2 单一契约源：E1~E11 数据实体、目录常量、5 条预置规则、3 组场景、
 * 默认状态，以及深拷贝 / 区间钳制 / 规则校验 / 白名单反序列化等纯函数。
 *
 * 约束：零系统依赖、零装饰器、无 enum、无 any、无 Map（统一 Record）。
 * 本文件可在无 ArkUI / 无 Kit 运行时的 Local Unit Test 环境直接加载。
 */

// ======================== 字符串字面量联合（不使用 enum） ========================

export type DeviceId = 'light' | 'fan' | 'ac' | 'curtain';
export type EnvField = 'temperature' | 'humidity' | 'illuminance';
export type CompareOp = 'GT' | 'GTE' | 'LT' | 'LTE' | 'EQ';
export type RuleLogic = 'AND';
export type LogStatus = 'APPLY' | 'SUPPRESSED' | 'NO_CHANGE';
export type SceneId = 'A' | 'B' | 'C' | 'CUSTOM';

/** E2：设备状态映射，按红线要求使用 Record 而非 Map。 */
export type DeviceStateMap = Record<string, string>;

// ======================== E1~E11 数据实体 ========================

/** E1 环境快照。 */
export interface EnvironmentSnapshot {
  temperature: number;
  humidity: number;
  illuminance: number;
  updatedAt: number;
}

/** E4 规则条件。 */
export interface Condition {
  field: EnvField;
  op: CompareOp;
  threshold: number;
}

/** E5 规则动作。 */
export interface RuleAction {
  deviceId: string;
  targetState: string;
}

/** E3 规则。 */
export interface Rule {
  id: string;
  name: string;
  enabled: boolean;
  priority: number;
  logic: string;
  conditions: Condition[];
  actions: RuleAction[];
  createdAt: number;
  updatedAt: number;
}

/** E6 条件追踪（含未通过项）。 */
export interface ConditionTrace {
  ruleId: string;
  field: string;
  op: string;
  threshold: number;
  actual: number;
  passed: boolean;
}

/** E7 冲突裁决日志条目。 */
export interface LogEntry {
  seq: number;
  ruleId: string;
  ruleName: string;
  priority: number;
  actionIndex: number;
  deviceId: string;
  targetState: string;
  fromState: string;
  toState: string;
  status: LogStatus;
  suppressedByRuleId: string;
  reason: string;
}

/** E8 设备变化（仅 APPLY 产生）。 */
export interface DeviceChange {
  deviceId: string;
  fromState: string;
  toState: string;
  ruleId: string;
  seq: number;
}

/** E9 单次评估的完整留档。 */
export interface ExecutionRecord {
  id: string;
  timestamp: number;
  sceneId: string;
  snapshot: EnvironmentSnapshot;
  matchedRuleIds: string[];
  conditionTraces: ConditionTrace[];
  entries: LogEntry[];
  deviceChanges: DeviceChange[];
  executionOrder: number[];
  conflictCount: number;
}

/** E10 应用全局状态（唯一权威状态 SSOT）。 */
export interface AppState {
  schemaVersion: number;
  devices: DeviceStateMap;
  environment: EnvironmentSnapshot;
  rules: Rule[];
  records: ExecutionRecord[];
  activeSceneId: string;
  lastUpdatedAt: number;
}

/** E11 引擎入参。now / recordId 由调用方注入，引擎不取时间、不取随机数。 */
export interface EvaluateInput {
  snapshot: EnvironmentSnapshot;
  rules: Rule[];
  devices: DeviceStateMap;
  sceneId: string;
  now: number;
  recordId: string;
}

/** E11 引擎出参。 */
export interface EvaluationResult {
  record: ExecutionRecord;
  nextDevices: DeviceStateMap;
  matchedRuleIds: string[];
  rejected: boolean;
}

/** 内部 7.4：动作候选。seq 仅由 RuleEngine.sortCandidates 赋值。 */
export interface ActionCandidate {
  ruleId: string;
  ruleName: string;
  priority: number;
  actionIndex: number;
  deviceId: string;
  targetState: string;
  seq: number;
}

/** 5.2 规则校验结果。 */
export interface ValidationResult {
  valid: boolean;
  errors: string[];
}

export interface DeviceSpec {
  id: string;
  label: string;
  states: string[];
  defaultState: string;
}

export interface EnvSpec {
  id: string;
  label: string;
  unit: string;
  min: number;
  max: number;
  /** 滑杆拖动吸附步长（PRD 7.2：温度/湿度 1，照度 50） */
  step: number;
  defaultValue: number;
}

export interface PresetScene {
  id: string;
  name: string;
  description: string;
  snapshot: EnvironmentSnapshot;
}

export type DeviceCatalog = Record<string, DeviceSpec>;
export type EnvCatalog = Record<string, EnvSpec>;

// ======================== 常量 ========================

export const SCHEMA_VERSION: number = 1;
export const MAX_RECORDS: number = 200;
export const STORAGE_NAME: string = 'dormlink_state';
export const STORAGE_KEY: string = 'app_state';
export const STORAGE_BACKUP_KEY: string = 'app_state_backup';
export const STORAGE_ERROR_KEY: string = 'last_restore_error';
export const CONFLICT_STRATEGY: string = 'PRIORITY_FIRST';

export const DEVICE_IDS: string[] = ['light', 'fan', 'ac', 'curtain'];
export const ENV_FIELDS: string[] = ['temperature', 'humidity', 'illuminance'];
export const COMPARE_OP_LIST: string[] = ['GT', 'GTE', 'LT', 'LTE', 'EQ'];
export const SCENE_IDS: string[] = ['A', 'B', 'C', 'CUSTOM'];
export const RULE_LOGIC_AND: string = 'AND';

/**
 * ArkTS 的 arkts-no-untyped-obj-literals 不接受非空 Record 对象字面量，
 * 因此目录类常量统一用「空 Record + 显式逐键赋值」的工厂构造。
 */
function buildCompareOpSymbol(): Record<string, string> {
  const out: Record<string, string> = {};
  out['GT'] = '>';
  out['GTE'] = '>=';
  out['LT'] = '<';
  out['LTE'] = '<=';
  out['EQ'] = '==';
  return out;
}

function buildDeviceCatalog(): DeviceCatalog {
  const out: DeviceCatalog = {};
  const light: DeviceSpec = { id: 'light', label: '灯光', states: ['OFF', 'ON', 'DIM'], defaultState: 'OFF' };
  const fan: DeviceSpec = { id: 'fan', label: '风扇', states: ['OFF', 'LOW', 'HIGH'], defaultState: 'OFF' };
  const ac: DeviceSpec = { id: 'ac', label: '空调', states: ['OFF', 'COOL', 'HEAT'], defaultState: 'OFF' };
  const curtain: DeviceSpec = {
    id: 'curtain', label: '窗帘', states: ['CLOSED', 'HALF', 'OPEN'], defaultState: 'CLOSED'
  };
  out['light'] = light;
  out['fan'] = fan;
  out['ac'] = ac;
  out['curtain'] = curtain;
  return out;
}

function buildEnvCatalog(): EnvCatalog {
  const out: EnvCatalog = {};
  const temperature: EnvSpec = {
    id: 'temperature', label: '温度', unit: '℃', min: 0, max: 45, step: 1, defaultValue: 26
  };
  const humidity: EnvSpec = {
    id: 'humidity', label: '湿度', unit: '%RH', min: 10, max: 95, step: 1, defaultValue: 55
  };
  const illuminance: EnvSpec = {
    id: 'illuminance', label: '照度', unit: 'lx', min: 0, max: 2000, step: 50, defaultValue: 300
  };
  out['temperature'] = temperature;
  out['humidity'] = humidity;
  out['illuminance'] = illuminance;
  return out;
}

function buildDefaultDevices(): DeviceStateMap {
  const out: DeviceStateMap = {};
  out['light'] = 'OFF';
  out['fan'] = 'OFF';
  out['ac'] = 'OFF';
  out['curtain'] = 'CLOSED';
  return out;
}

/** 运算符常量与展示符号。 */
export const COMPARE_OP_SYMBOL: Record<string, string> = buildCompareOpSymbol();

export const DEVICE_CATALOG: DeviceCatalog = buildDeviceCatalog();

/** clamp 边界：temperature 0-45、humidity 10-95、illuminance 0-2000。 */
export const ENV_CATALOG: EnvCatalog = buildEnvCatalog();

// ======================== 判定与纯工具函数 ========================

/** 有限数判定：NaN 自比较为假；无穷大做减法得到 NaN，有限数相减恒为 0。 */
export function isFiniteNumber(value: number): boolean {
  return value === value && (value - value) === 0;
}

export function isValidDeviceId(deviceId: string): boolean {
  return DEVICE_IDS.indexOf(deviceId) >= 0;
}

export function isValidDeviceState(deviceId: string, state: string): boolean {
  if (!isValidDeviceId(deviceId)) {
    return false;
  }
  return DEVICE_CATALOG[deviceId].states.indexOf(state) >= 0;
}

export function isValidEnvField(field: string): boolean {
  return ENV_FIELDS.indexOf(field) >= 0;
}

export function isValidCompareOp(op: string): boolean {
  return COMPARE_OP_LIST.indexOf(op) >= 0;
}

/** 按字段读取环境值；非法字段返回 0，由调用方先做字段校验。 */
export function readEnvValue(snapshot: EnvironmentSnapshot, field: string): number {
  if (field === 'temperature') {
    return snapshot.temperature;
  }
  if (field === 'humidity') {
    return snapshot.humidity;
  }
  if (field === 'illuminance') {
    return snapshot.illuminance;
  }
  return 0;
}

/** 环境值钳制：非有限值回落默认值（EX-01 的 Mock 路径），越界按 7.2 区间截断。 */
export function clampValue(field: string, value: number): number {
  if (!isValidEnvField(field)) {
    return value;
  }
  const spec: EnvSpec = ENV_CATALOG[field];
  if (!isFiniteNumber(value)) {
    return spec.defaultValue;
  }
  if (value < spec.min) {
    return spec.min;
  }
  if (value > spec.max) {
    return spec.max;
  }
  return value;
}

/** 引擎入口校验：三项必须有限且落在各自量程内。 */
export function isValidEnvironment(snapshot: EnvironmentSnapshot): boolean {
  if (!isFiniteNumber(snapshot.temperature) ||
      !isFiniteNumber(snapshot.humidity) ||
      !isFiniteNumber(snapshot.illuminance)) {
    return false;
  }
  const t: EnvSpec = ENV_CATALOG['temperature'];
  const h: EnvSpec = ENV_CATALOG['humidity'];
  const l: EnvSpec = ENV_CATALOG['illuminance'];
  return snapshot.temperature >= t.min && snapshot.temperature <= t.max &&
         snapshot.humidity >= h.min && snapshot.humidity <= h.max &&
         snapshot.illuminance >= l.min && snapshot.illuminance <= l.max;
}

/**
 * 规则字段白名单校验，返回错误列表。
 * 同时被 RuleEngine.validateRule（新增/编辑规则）与 sanitizeAppState（恢复规则）复用，
 * 避免引擎与模型层出现两份不一致的校验实现。
 */
export function validateRuleFields(rule: Rule): string[] {
  const errors: string[] = [];
  if (rule.id.length === 0) {
    errors.push('规则 id 不能为空');
  }
  if (rule.name.length === 0) {
    errors.push('规则名称不能为空');
  }
  if (typeof rule.enabled !== 'boolean') {
    errors.push('enabled 必须为布尔值');
  }
  // PRD 冻结契约：priority 合法区间 1–100（越界非法）。
  if (!isFiniteNumber(rule.priority) || rule.priority < 1 || rule.priority > 100) {
    errors.push('priority 必须为 1-100 的有限数');
  }
  if (rule.logic !== RULE_LOGIC_AND) {
    errors.push('logic 仅支持 AND');
  }
  if (rule.conditions.length === 0) {
    errors.push('至少需要一个条件');
  }
  for (let i = 0; i < rule.conditions.length; i++) {
    const c: Condition = rule.conditions[i];
    if (!isValidEnvField(c.field)) {
      errors.push('条件字段非法');
      continue;
    }
    if (!isValidCompareOp(c.op)) {
      errors.push('比较运算符非法');
    }
    if (!isFiniteNumber(c.threshold)) {
      errors.push('阈值必须为有限数');
    } else {
      const spec: EnvSpec = ENV_CATALOG[c.field];
      if (c.threshold < spec.min || c.threshold > spec.max) {
        errors.push('阈值超出环境量程');
      }
    }
  }
  if (rule.actions.length === 0) {
    errors.push('至少需要一个动作');
  }
  const seenDevices: Record<string, boolean> = {};
  for (let i = 0; i < rule.actions.length; i++) {
    const a: RuleAction = rule.actions[i];
    if (!isValidDeviceState(a.deviceId, a.targetState)) {
      errors.push('动作设备或目标状态非法');
    }
    if (seenDevices[a.deviceId] === true) {
      errors.push('同一规则内同一设备存在重复动作');
    }
    seenDevices[a.deviceId] = true;
  }
  if (!isFiniteNumber(rule.createdAt) || !isFiniteNumber(rule.updatedAt)) {
    errors.push('规则时间戳必须为有限数');
  }
  return errors;
}

// ======================== 深拷贝工具（保证纯函数不改入参） ========================

export function cloneDevices(src: DeviceStateMap): DeviceStateMap {
  const out: DeviceStateMap = {};
  const keys: string[] = Object.keys(src);
  for (let i = 0; i < keys.length; i++) {
    out[keys[i]] = src[keys[i]];
  }
  return out;
}

export function cloneEnvironment(src: EnvironmentSnapshot): EnvironmentSnapshot {
  const out: EnvironmentSnapshot = {
    temperature: src.temperature,
    humidity: src.humidity,
    illuminance: src.illuminance,
    updatedAt: src.updatedAt
  };
  return out;
}

export function cloneCondition(src: Condition): Condition {
  const out: Condition = { field: src.field, op: src.op, threshold: src.threshold };
  return out;
}

export function cloneRuleAction(src: RuleAction): RuleAction {
  const out: RuleAction = { deviceId: src.deviceId, targetState: src.targetState };
  return out;
}

export function cloneRule(src: Rule): Rule {
  const conditions: Condition[] = [];
  for (let i = 0; i < src.conditions.length; i++) {
    conditions.push(cloneCondition(src.conditions[i]));
  }
  const actions: RuleAction[] = [];
  for (let i = 0; i < src.actions.length; i++) {
    actions.push(cloneRuleAction(src.actions[i]));
  }
  const out: Rule = {
    id: src.id,
    name: src.name,
    enabled: src.enabled,
    priority: src.priority,
    logic: src.logic,
    conditions: conditions,
    actions: actions,
    createdAt: src.createdAt,
    updatedAt: src.updatedAt
  };
  return out;
}

export function cloneRules(src: Rule[]): Rule[] {
  const out: Rule[] = [];
  for (let i = 0; i < src.length; i++) {
    out.push(cloneRule(src[i]));
  }
  return out;
}

export function cloneConditionTrace(src: ConditionTrace): ConditionTrace {
  const out: ConditionTrace = {
    ruleId: src.ruleId,
    field: src.field,
    op: src.op,
    threshold: src.threshold,
    actual: src.actual,
    passed: src.passed
  };
  return out;
}

export function cloneLogEntry(src: LogEntry): LogEntry {
  const out: LogEntry = {
    seq: src.seq,
    ruleId: src.ruleId,
    ruleName: src.ruleName,
    priority: src.priority,
    actionIndex: src.actionIndex,
    deviceId: src.deviceId,
    targetState: src.targetState,
    fromState: src.fromState,
    toState: src.toState,
    status: src.status,
    suppressedByRuleId: src.suppressedByRuleId,
    reason: src.reason
  };
  return out;
}

export function cloneDeviceChange(src: DeviceChange): DeviceChange {
  const out: DeviceChange = {
    deviceId: src.deviceId,
    fromState: src.fromState,
    toState: src.toState,
    ruleId: src.ruleId,
    seq: src.seq
  };
  return out;
}

export function cloneExecutionRecord(src: ExecutionRecord): ExecutionRecord {
  const matchedRuleIds: string[] = [];
  for (let i = 0; i < src.matchedRuleIds.length; i++) {
    matchedRuleIds.push(src.matchedRuleIds[i]);
  }
  const conditionTraces: ConditionTrace[] = [];
  for (let i = 0; i < src.conditionTraces.length; i++) {
    conditionTraces.push(cloneConditionTrace(src.conditionTraces[i]));
  }
  const entries: LogEntry[] = [];
  for (let i = 0; i < src.entries.length; i++) {
    entries.push(cloneLogEntry(src.entries[i]));
  }
  const deviceChanges: DeviceChange[] = [];
  for (let i = 0; i < src.deviceChanges.length; i++) {
    deviceChanges.push(cloneDeviceChange(src.deviceChanges[i]));
  }
  const executionOrder: number[] = [];
  for (let i = 0; i < src.executionOrder.length; i++) {
    executionOrder.push(src.executionOrder[i]);
  }
  const out: ExecutionRecord = {
    id: src.id,
    timestamp: src.timestamp,
    sceneId: src.sceneId,
    snapshot: cloneEnvironment(src.snapshot),
    matchedRuleIds: matchedRuleIds,
    conditionTraces: conditionTraces,
    entries: entries,
    deviceChanges: deviceChanges,
    executionOrder: executionOrder,
    conflictCount: src.conflictCount
  };
  return out;
}

/** records 上限 200 条 FIFO：保留最新的 200 条。 */
export function capRecords(src: ExecutionRecord[]): ExecutionRecord[] {
  const out: ExecutionRecord[] = [];
  const start: number = src.length > MAX_RECORDS ? src.length - MAX_RECORDS : 0;
  for (let i = start; i < src.length; i++) {
    out.push(cloneExecutionRecord(src[i]));
  }
  return out;
}

export function cloneAppState(src: AppState): AppState {
  const out: AppState = {
    schemaVersion: src.schemaVersion,
    devices: cloneDevices(src.devices),
    environment: cloneEnvironment(src.environment),
    rules: cloneRules(src.rules),
    records: capRecords(src.records),
    activeSceneId: src.activeSceneId,
    lastUpdatedAt: src.lastUpdatedAt
  };
  return out;
}

/** 生成全新的默认状态深拷贝，避免任何调用方改动 DEFAULT_STATE 常量。 */
export function createDefaultState(): AppState {
  return cloneAppState(DEFAULT_STATE);
}

export function cloneEvaluationResult(src: EvaluationResult): EvaluationResult {
  const matchedRuleIds: string[] = [];
  for (let i = 0; i < src.matchedRuleIds.length; i++) {
    matchedRuleIds.push(src.matchedRuleIds[i]);
  }
  const out: EvaluationResult = {
    record: cloneExecutionRecord(src.record),
    nextDevices: cloneDevices(src.nextDevices),
    matchedRuleIds: matchedRuleIds,
    rejected: src.rejected
  };
  return out;
}

/** 空记录：用于非法快照被拒时的返回值与 ViewModel 的初始 lastResult。 */
export function createEmptyRecord(sceneId: string, now: number, recordId: string,
                                  snapshot: EnvironmentSnapshot): ExecutionRecord {
  const out: ExecutionRecord = {
    id: recordId,
    timestamp: now,
    sceneId: sceneId,
    snapshot: cloneEnvironment(snapshot),
    matchedRuleIds: [],
    conditionTraces: [],
    entries: [],
    deviceChanges: [],
    executionOrder: [],
    conflictCount: 0
  };
  return out;
}

export function createEmptyResult(): EvaluationResult {
  const out: EvaluationResult = {
    record: createEmptyRecord('A', 0, '', DEFAULT_ENVIRONMENT),
    nextDevices: cloneDevices(DEFAULT_DEVICES),
    matchedRuleIds: [],
    rejected: false
  };
  return out;
}

// ======================== 预置数据与默认态 ========================

export const DEFAULT_DEVICES: DeviceStateMap = buildDefaultDevices();

/** Q5/Q6：时间戳常量统一置 0，由 ViewModel 首次启动用注入 clock 填充。 */
export const DEFAULT_ENVIRONMENT: EnvironmentSnapshot = {
  temperature: 26,
  humidity: 55,
  illuminance: 300,
  updatedAt: 0
};

/** 5 条预置规则：动作顺序即 actionIndex 顺序，逐字对应冻结契约。 */
export const DEFAULT_RULES: Rule[] = [
  {
    id: 'R1',
    name: '夜间补光',
    enabled: true,
    priority: 30,
    logic: 'AND',
    conditions: [
      { field: 'illuminance', op: 'LT', threshold: 200 }
    ],
    actions: [
      { deviceId: 'light', targetState: 'DIM' }
    ],
    createdAt: 0,
    updatedAt: 0
  },
  {
    id: 'R2',
    name: '高温制冷',
    enabled: true,
    priority: 60,
    logic: 'AND',
    conditions: [
      { field: 'temperature', op: 'GTE', threshold: 30 }
    ],
    actions: [
      { deviceId: 'ac', targetState: 'COOL' },
      { deviceId: 'fan', targetState: 'LOW' }
    ],
    createdAt: 0,
    updatedAt: 0
  },
  {
    id: 'R3',
    name: '高温高湿强排',
    enabled: true,
    priority: 80,
    logic: 'AND',
    conditions: [
      { field: 'temperature', op: 'GTE', threshold: 28 },
      { field: 'humidity', op: 'GTE', threshold: 70 }
    ],
    actions: [
      { deviceId: 'ac', targetState: 'COOL' },
      { deviceId: 'fan', targetState: 'HIGH' },
      { deviceId: 'curtain', targetState: 'HALF' }
    ],
    createdAt: 0,
    updatedAt: 0
  },
  {
    id: 'R4',
    name: '低温暗夜取暖',
    enabled: true,
    priority: 50,
    logic: 'AND',
    conditions: [
      { field: 'temperature', op: 'LTE', threshold: 20 },
      { field: 'illuminance', op: 'LT', threshold: 500 }
    ],
    actions: [
      { deviceId: 'ac', targetState: 'HEAT' },
      { deviceId: 'light', targetState: 'ON' },
      { deviceId: 'curtain', targetState: 'CLOSED' }
    ],
    createdAt: 0,
    updatedAt: 0
  },
  {
    id: 'R5',
    name: '日间采光节能',
    enabled: true,
    priority: 40,
    logic: 'AND',
    conditions: [
      { field: 'illuminance', op: 'GTE', threshold: 1000 }
    ],
    actions: [
      { deviceId: 'light', targetState: 'OFF' },
      { deviceId: 'curtain', targetState: 'OPEN' }
    ],
    createdAt: 0,
    updatedAt: 0
  }
];

/** 3 组预置场景。 */
export const PRESET_SCENES: PresetScene[] = [
  {
    id: 'A',
    name: '酷暑高湿夜',
    description: '32℃ / 78%RH / 120lx，命中 R3、R2、R1 并产生 2 处冲突',
    snapshot: { temperature: 32, humidity: 78, illuminance: 120, updatedAt: 0 }
  },
  {
    id: 'B',
    name: '低温暗夜',
    description: '18℃ / 60%RH / 100lx，命中 R4、R1 并产生 1 处冲突',
    snapshot: { temperature: 18, humidity: 60, illuminance: 100, updatedAt: 0 }
  },
  {
    id: 'C',
    name: '清朗日间',
    description: '24℃ / 50%RH / 1200lx，仅命中 R5，无冲突',
    snapshot: { temperature: 24, humidity: 50, illuminance: 1200, updatedAt: 0 }
  }
];

export const DEFAULT_STATE: AppState = {
  schemaVersion: SCHEMA_VERSION,
  devices: cloneDevices(DEFAULT_DEVICES),
  environment: cloneEnvironment(DEFAULT_ENVIRONMENT),
  rules: cloneRules(DEFAULT_RULES),
  records: [],
  activeSceneId: 'A',
  lastUpdatedAt: 0
};

// ======================== JSON.parse 白名单反序列化 ========================

type RawObject = Record<string, Object>;

function asRawObject(value: Object | undefined): RawObject | null {
  if (value === undefined || value === null) {
    return null;
  }
  if (Array.isArray(value) || typeof value !== 'object') {
    return null;
  }
  return value as RawObject;
}

function asRawArray(value: Object | undefined): Object[] | null {
  if (value === undefined || value === null || !Array.isArray(value)) {
    return null;
  }
  return value as Object[];
}

function readNumber(root: RawObject, key: string, fallback: number): number {
  const v: Object | undefined = root[key];
  if (v === undefined || typeof v !== 'number') {
    return fallback;
  }
  const n: number = v as number;
  return isFiniteNumber(n) ? n : fallback;
}

function readString(root: RawObject, key: string, fallback: string): string {
  const v: Object | undefined = root[key];
  if (v === undefined || typeof v !== 'string') {
    return fallback;
  }
  return v as string;
}

function readBoolean(root: RawObject, key: string, fallback: boolean): boolean {
  const v: Object | undefined = root[key];
  if (v === undefined || typeof v !== 'boolean') {
    return fallback;
  }
  return v as boolean;
}

function readStringArray(value: Object | undefined): string[] | null {
  const arr: Object[] | null = asRawArray(value);
  if (arr === null) {
    return null;
  }
  const out: string[] = [];
  for (let i = 0; i < arr.length; i++) {
    if (typeof arr[i] !== 'string') {
      return null;
    }
    out.push(arr[i] as string);
  }
  return out;
}

function readNumberArray(value: Object | undefined): number[] | null {
  const arr: Object[] | null = asRawArray(value);
  if (arr === null) {
    return null;
  }
  const out: number[] = [];
  for (let i = 0; i < arr.length; i++) {
    if (typeof arr[i] !== 'number') {
      return null;
    }
    out.push(arr[i] as number);
  }
  return out;
}

function readEnvironment(root: RawObject): EnvironmentSnapshot | null {
  const out: EnvironmentSnapshot = {
    temperature: readNumber(root, 'temperature', -1),
    humidity: readNumber(root, 'humidity', -1),
    illuminance: readNumber(root, 'illuminance', -1),
    updatedAt: readNumber(root, 'updatedAt', 0)
  };
  return isValidEnvironment(out) ? out : null;
}

function readTrace(item: Object): ConditionTrace {
  const r: RawObject | null = asRawObject(item);
  if (r === null) {
    const empty: ConditionTrace = {
      ruleId: '', field: '', op: '', threshold: 0, actual: 0, passed: false
    };
    return empty;
  }
  const out: ConditionTrace = {
    ruleId: readString(r, 'ruleId', ''),
    field: readString(r, 'field', ''),
    op: readString(r, 'op', ''),
    threshold: readNumber(r, 'threshold', 0),
    actual: readNumber(r, 'actual', 0),
    passed: readBoolean(r, 'passed', false)
  };
  return out;
}

function readLogEntry(item: Object): LogEntry {
  const r: RawObject | null = asRawObject(item);
  if (r === null) {
    const empty: LogEntry = {
      seq: 0, ruleId: '', ruleName: '', priority: 0, actionIndex: 0,
      deviceId: '', targetState: '', fromState: '', toState: '',
      status: 'NO_CHANGE', suppressedByRuleId: '', reason: ''
    };
    return empty;
  }
  let status: LogStatus = 'NO_CHANGE';
  const statusText: string = readString(r, 'status', 'NO_CHANGE');
  if (statusText === 'APPLY') {
    status = 'APPLY';
  } else if (statusText === 'SUPPRESSED') {
    status = 'SUPPRESSED';
  }
  const out: LogEntry = {
    seq: readNumber(r, 'seq', 0),
    ruleId: readString(r, 'ruleId', ''),
    ruleName: readString(r, 'ruleName', ''),
    priority: readNumber(r, 'priority', 0),
    actionIndex: readNumber(r, 'actionIndex', 0),
    deviceId: readString(r, 'deviceId', ''),
    targetState: readString(r, 'targetState', ''),
    fromState: readString(r, 'fromState', ''),
    toState: readString(r, 'toState', ''),
    status: status,
    suppressedByRuleId: readString(r, 'suppressedByRuleId', ''),
    reason: readString(r, 'reason', '')
  };
  return out;
}

function readDeviceChange(item: Object): DeviceChange {
  const r: RawObject | null = asRawObject(item);
  if (r === null) {
    const empty: DeviceChange = { deviceId: '', fromState: '', toState: '', ruleId: '', seq: 0 };
    return empty;
  }
  const out: DeviceChange = {
    deviceId: readString(r, 'deviceId', ''),
    fromState: readString(r, 'fromState', ''),
    toState: readString(r, 'toState', ''),
    ruleId: readString(r, 'ruleId', ''),
    seq: readNumber(r, 'seq', 0)
  };
  return out;
}

function readExecutionRecord(item: Object): ExecutionRecord | null {
  const r: RawObject | null = asRawObject(item);
  if (r === null) {
    return null;
  }
  const id: string = readString(r, 'id', '');
  const timestamp: number = readNumber(r, 'timestamp', -1);
  const sceneId: string = readString(r, 'sceneId', '');
  const conflictCount: number = readNumber(r, 'conflictCount', -1);
  if (id.length === 0 || timestamp < 0 || sceneId.length === 0 || conflictCount < 0) {
    return null;
  }
  const snapshotRaw: RawObject | null = asRawObject(r['snapshot']);
  if (snapshotRaw === null) {
    return null;
  }
  const snapshot: EnvironmentSnapshot | null = readEnvironment(snapshotRaw);
  if (snapshot === null) {
    return null;
  }
  const matchedRuleIds: string[] | null = readStringArray(r['matchedRuleIds']);
  const executionOrder: number[] | null = readNumberArray(r['executionOrder']);
  const tracesRaw: Object[] | null = asRawArray(r['conditionTraces']);
  const entriesRaw: Object[] | null = asRawArray(r['entries']);
  const changesRaw: Object[] | null = asRawArray(r['deviceChanges']);
  if (matchedRuleIds === null || executionOrder === null ||
      tracesRaw === null || entriesRaw === null || changesRaw === null) {
    return null;
  }
  const conditionTraces: ConditionTrace[] = [];
  for (let i = 0; i < tracesRaw.length; i++) {
    conditionTraces.push(readTrace(tracesRaw[i]));
  }
  const entries: LogEntry[] = [];
  for (let i = 0; i < entriesRaw.length; i++) {
    entries.push(readLogEntry(entriesRaw[i]));
  }
  const deviceChanges: DeviceChange[] = [];
  for (let i = 0; i < changesRaw.length; i++) {
    deviceChanges.push(readDeviceChange(changesRaw[i]));
  }
  const out: ExecutionRecord = {
    id: id,
    timestamp: timestamp,
    sceneId: sceneId,
    snapshot: snapshot,
    matchedRuleIds: matchedRuleIds,
    conditionTraces: conditionTraces,
    entries: entries,
    deviceChanges: deviceChanges,
    executionOrder: executionOrder,
    conflictCount: conflictCount
  };
  return out;
}

function readRule(item: Object): Rule | null {
  const r: RawObject | null = asRawObject(item);
  if (r === null) {
    return null;
  }
  const id: string = readString(r, 'id', '');
  const name: string = readString(r, 'name', '');
  const enabled: boolean = readBoolean(r, 'enabled', false);
  const priority: number = readNumber(r, 'priority', -1);
  const logic: string = readString(r, 'logic', '');
  const createdAt: number = readNumber(r, 'createdAt', -1);
  const updatedAt: number = readNumber(r, 'updatedAt', -1);
  const condsRaw: Object[] | null = asRawArray(r['conditions']);
  const actsRaw: Object[] | null = asRawArray(r['actions']);
  if (priority < 1 || priority > 100 || createdAt < 0 || updatedAt < 0 ||
      condsRaw === null || actsRaw === null) {
    return null;
  }
  const conditions: Condition[] = [];
  for (let i = 0; i < condsRaw.length; i++) {
    const c: RawObject | null = asRawObject(condsRaw[i]);
    if (c === null) {
      return null;
    }
    const field: string = readString(c, 'field', '');
    const op: string = readString(c, 'op', '');
    const threshold: number = readNumber(c, 'threshold', -1);
    if (!isValidEnvField(field) || !isValidCompareOp(op) || !isFiniteNumber(threshold)) {
      return null;
    }
    const condition: Condition = { field: field as EnvField, op: op as CompareOp, threshold: threshold };
    conditions.push(condition);
  }
  const actions: RuleAction[] = [];
  for (let i = 0; i < actsRaw.length; i++) {
    const a: RawObject | null = asRawObject(actsRaw[i]);
    if (a === null) {
      return null;
    }
    const deviceId: string = readString(a, 'deviceId', '');
    const targetState: string = readString(a, 'targetState', '');
    if (!isValidDeviceState(deviceId, targetState)) {
      return null;
    }
    const action: RuleAction = { deviceId: deviceId, targetState: targetState };
    actions.push(action);
  }
  const rule: Rule = {
    id: id,
    name: name,
    enabled: enabled,
    priority: priority,
    logic: logic,
    conditions: conditions,
    actions: actions,
    createdAt: createdAt,
    updatedAt: updatedAt
  };
  return validateRuleFields(rule).length === 0 ? rule : null;
}

/**
 * JSON.parse 结果的白名单校验：逐字段重建 AppState，绝不直接 as AppState 信任。
 * 校验失败返回 null，由调用方回落 DEFAULT_STATE 深拷贝。
 */
export function sanitizeAppState(raw: string): AppState | null {
  if (raw.length === 0) {
    return null;
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(raw);
  } catch (err) {
    return null;
  }
  const root: RawObject | null = asRawObject(parsed);
  if (root === null) {
    return null;
  }
  if (readNumber(root, 'schemaVersion', -1) !== SCHEMA_VERSION) {
    return null;
  }

  const devicesRaw: RawObject | null = asRawObject(root['devices']);
  if (devicesRaw === null) {
    return null;
  }
  const devices: DeviceStateMap = {};
  for (let i = 0; i < DEVICE_IDS.length; i++) {
    const deviceId: string = DEVICE_IDS[i];
    const state: string = readString(devicesRaw, deviceId, '');
    if (!isValidDeviceState(deviceId, state)) {
      return null;
    }
    devices[deviceId] = state;
  }

  const envRaw: RawObject | null = asRawObject(root['environment']);
  if (envRaw === null) {
    return null;
  }
  const environment: EnvironmentSnapshot | null = readEnvironment(envRaw);
  if (environment === null) {
    return null;
  }

  const rulesRaw: Object[] | null = asRawArray(root['rules']);
  if (rulesRaw === null) {
    return null;
  }
  const rules: Rule[] = [];
  for (let i = 0; i < rulesRaw.length; i++) {
    const rule: Rule | null = readRule(rulesRaw[i]);
    if (rule === null) {
      return null;
    }
    rules.push(rule);
  }

  const recordsRaw: Object[] | null = asRawArray(root['records']);
  if (recordsRaw === null) {
    return null;
  }
  const start: number = recordsRaw.length > MAX_RECORDS ? recordsRaw.length - MAX_RECORDS : 0;
  const records: ExecutionRecord[] = [];
  for (let i = start; i < recordsRaw.length; i++) {
    const record: ExecutionRecord | null = readExecutionRecord(recordsRaw[i]);
    if (record === null) {
      return null;
    }
    records.push(record);
  }

  const activeSceneId: string = readString(root, 'activeSceneId', '');
  if (SCENE_IDS.indexOf(activeSceneId) < 0) {
    return null;
  }
  const lastUpdatedAt: number = readNumber(root, 'lastUpdatedAt', -1);
  if (lastUpdatedAt < 0) {
    return null;
  }

  const state: AppState = {
    schemaVersion: SCHEMA_VERSION,
    devices: devices,
    environment: environment,
    rules: rules,
    records: records,
    activeSceneId: activeSceneId,
    lastUpdatedAt: lastUpdatedAt
  };
  return state;
}
