import localUnitTest from './LocalUnit.test';
import ruleEngineTest from './RuleEngine.test';
import mockEnvironmentTest from './MockEnvironment.test';
import ruleValidationTest from './RuleValidation.test';
import persistenceTest from './Persistence.test';
import recordsCapTest from './RecordsCap.test';

export default function testsuite() {
  localUnitTest();
  ruleEngineTest();
  mockEnvironmentTest();
  ruleValidationTest();
  persistenceTest();
  recordsCapTest();
}
