export * from './generated/entity_subclasses.js';
export * from './generated/remote_operations.js';
export * from './custom/TaskEntityNames.js';
export * from './custom/TaskConfiguration.js';
export * from './custom/TaskEntitySubclass.js';
export * from './custom/TaskDependencyEntitySubclass.js';
export * from './custom/TaskRiskAssessmentEntitySubclass.js';
export * from './custom/TaskTypeHelpers.js';

/**
 * Forces the entity subclasses to be included in the build despite tree-shaking.
 * Call this from your application bootstrap.
 */
export function LoadGeneratedEntities() {
}
