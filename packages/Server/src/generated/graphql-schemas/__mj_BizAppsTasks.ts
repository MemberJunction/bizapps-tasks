/********************************************************************************
* ALL ENTITIES - TypeGraphQL Type Class Definition - AUTO GENERATED FILE
* Generated Entities and Resolvers for Server
*
*   >>> DO NOT MODIFY THIS FILE!!!!!!!!!!!!
*   >>> YOUR CHANGES WILL BE OVERWRITTEN
*   >>> THE NEXT TIME THIS FILE IS GENERATED
*
**********************************************************************************/
import { Arg, Ctx, Int, Query, Resolver, Field, Float, ObjectType, InputType, Mutation,
            PubSub, PubSubEngine, ResolverBase, RunViewByIDInput, RunViewByNameInput, RunDynamicViewInput,
            AppContext, KeyValuePairInput, DeleteOptionsInput, GraphQLTimestamp as Timestamp,
            GetReadOnlyProvider, GetReadWriteProvider, RestoreContextInput } from '@memberjunction/server';
import { Metadata, EntityPermissionType, CompositeKey, UserInfo } from '@memberjunction/core'

import { MaxLength } from 'class-validator';
import * as mj_core_schema_server_object_types from '@memberjunction/server'


import { mjBizAppsTasksMeetingAgendaItemTypeEntity, mjBizAppsTasksMeetingAgendaItemEntity, mjBizAppsTasksMeetingAttendeeEntity, mjBizAppsTasksMeetingDecisionEntity, mjBizAppsTasksMeetingLinkEntity, mjBizAppsTasksMeetingNoteEntity, mjBizAppsTasksMeetingSeriesEntity, mjBizAppsTasksMeetingSeriesAttendeeEntity, mjBizAppsTasksMeetingTranscriptEntity, mjBizAppsTasksMeetingTypeEntity, mjBizAppsTasksMeetingEntity, mjBizAppsTasksTaskActivityEntity, mjBizAppsTasksTaskAgentRunEntity, mjBizAppsTasksTaskAssignmentEntity, mjBizAppsTasksTaskCategoryEntity, mjBizAppsTasksTaskCheckInEntity, mjBizAppsTasksTaskCommentEntity, mjBizAppsTasksTaskDecisionOutcomeEntity, mjBizAppsTasksTaskDecisionEntity, mjBizAppsTasksTaskDependencyEntity, mjBizAppsTasksTaskLinkEntity, mjBizAppsTasksTaskNotificationConfigEntity, mjBizAppsTasksTaskNotificationLogEntity, mjBizAppsTasksTaskRiskAssessmentEntity, mjBizAppsTasksTaskRoleEntity, mjBizAppsTasksTaskTagLinkEntity, mjBizAppsTasksTaskTagEntity, mjBizAppsTasksTaskTemplateItemDependencyEntity, mjBizAppsTasksTaskTemplateItemRoleEntity, mjBizAppsTasksTaskTemplateItemEntity, mjBizAppsTasksTaskTemplateEntity, mjBizAppsTasksTaskTimeEntryEntity, mjBizAppsTasksTaskTimeEntryLinkEntity, mjBizAppsTasksTaskTimerEntity, mjBizAppsTasksTaskTypeStatusEntity, mjBizAppsTasksTaskTypeEntity, mjBizAppsTasksTaskEntity, mjBizAppsTasksTimeApproverEntity, mjBizAppsTasksTimesheetApprovalEntity, mjBizAppsTasksTimesheetLinkEntity, mjBizAppsTasksTimesheetScheduleEntity, mjBizAppsTasksTimesheetEntity, mjBizAppsTasksVideoProviderEntity, mjBizAppsTasksWorkReportItemEntity, mjBizAppsTasksWorkReportEntity } from '@mj-biz-apps/tasks-entities';
    

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Agenda Item Types
//****************************************************************************
@ObjectType({ description: "A kind of agenda item: Information, Discussion, Decision, Report, Presentation, Action review, Break, or one an app adds, such as Committees' Vote. A lookup rather than a fixed list, so apps extend it." })
export class mjBizAppsTasksMeetingAgendaItemType_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The type's display name. Unique."}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true, description: "A stable code apps and agenda templates refer to. Unique."}) 
    @MaxLength(50)
    Code?: string;
        
    @Field({nullable: true, description: "What items of this type are for."}) 
    Description?: string;
        
    @Field({nullable: true, description: "Font Awesome icon class shown beside the item."}) 
    @MaxLength(100)
    IconClass?: string;
        
    @Field(() => Int, {nullable: true, description: "How long an item of this type takes unless the agenda says otherwise. More than 0."}) 
    DefaultDurationMinutes?: number;
        
    @Field(() => Boolean, {nullable: true, description: "When false, the type is kept for existing items but not offered for new ones."}) 
    IsActive?: boolean;
        
    @Field(() => Int, {nullable: true, description: "Display order among types."}) 
    Sequence?: number;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Agenda Item Types
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingAgendaItemTypeInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    IconClass: string | null;

    @Field(() => Int, { nullable: true })
    DefaultDurationMinutes: number | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Agenda Item Types
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingAgendaItemTypeInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    IconClass?: string | null;

    @Field(() => Int, { nullable: true })
    DefaultDurationMinutes?: number | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Agenda Item Types
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingAgendaItemTypeViewResult {
    @Field(() => [mjBizAppsTasksMeetingAgendaItemType_])
    Results: mjBizAppsTasksMeetingAgendaItemType_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingAgendaItemType_)
export class mjBizAppsTasksMeetingAgendaItemTypeResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingAgendaItemTypeViewResult)
    async RunmjBizAppsTasksMeetingAgendaItemTypeViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingAgendaItemTypeViewResult)
    async RunmjBizAppsTasksMeetingAgendaItemTypeViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingAgendaItemTypeViewResult)
    async RunmjBizAppsTasksMeetingAgendaItemTypeDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Agenda Item Types';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingAgendaItemType_, { nullable: true })
    async mjBizAppsTasksMeetingAgendaItemType(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingAgendaItemType_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Agenda Item Types', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingAgendaItemTypes')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Agenda Item Types', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Agenda Item Types', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingAgendaItemType_)
    async CreatemjBizAppsTasksMeetingAgendaItemType(
        @Arg('input', () => CreatemjBizAppsTasksMeetingAgendaItemTypeInput) input: CreatemjBizAppsTasksMeetingAgendaItemTypeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Agenda Item Types', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingAgendaItemType_)
    async UpdatemjBizAppsTasksMeetingAgendaItemType(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingAgendaItemTypeInput) input: UpdatemjBizAppsTasksMeetingAgendaItemTypeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Agenda Item Types', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingAgendaItemType_)
    async DeletemjBizAppsTasksMeetingAgendaItemType(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Agenda Item Types', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Agenda Items
//****************************************************************************
@ObjectType({ description: "One item on a meeting's agenda, nestable under a parent item of the same meeting, with its type, presenter, planned duration, what happened to it and what was agreed." })
export class mjBizAppsTasksMeetingAgendaItem_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The meeting the item is on the agenda of."}) 
    @MaxLength(36)
    MeetingID?: string;
        
    @Field({nullable: true, description: "The item this one sits under, for a sub-item. Same meeting, no cycle."}) 
    @MaxLength(36)
    ParentID?: string;
        
    @Field(() => Int, {nullable: true, description: "Order among its siblings."}) 
    Sequence?: number;
        
    @Field({nullable: true, description: "The item's title."}) 
    @MaxLength(500)
    Name?: string;
        
    @Field({nullable: true, description: "What the item covers, in Markdown."}) 
    Description?: string;
        
    @Field({nullable: true, description: "The agenda item type: Information, Discussion, Decision, and so on."}) 
    @MaxLength(36)
    TypeID?: string;
        
    @Field({nullable: true, description: "The person who presents the item."}) 
    @MaxLength(36)
    PresenterPersonID?: string;
        
    @Field(() => Int, {nullable: true, description: "How long the item is planned to take. 0 or more."}) 
    DurationMinutes?: number;
        
    @Field({nullable: true, description: "Planned, InProgress, Done, Deferred or Skipped."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "When the item was started, from the live meeting."}) 
    StartedAt?: Date;
        
    @Field({nullable: true, description: "When the item was ended."}) 
    EndedAt?: Date;
        
    @Field({nullable: true, description: "What was agreed, in a sentence or two."}) 
    Outcome?: string;
        
    @Field({nullable: true, description: "The later meeting a deferred item moved to."}) 
    @MaxLength(36)
    DeferredToMeetingID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Meeting?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    Parent?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Type?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    PresenterPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    DeferredToMeeting?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    RootParentID?: string;
        
    @Field(() => Int, {nullable: true}) 
    ParentIDDepth?: number;
        
    @Field({nullable: true}) 
    ParentIDPath?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    ParentIDIsLeaf?: boolean;
        
    @Field(() => Int, {nullable: true}) 
    ParentIDChildCount?: number;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Agenda Items
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingAgendaItemInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    ParentID: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    TypeID: string | null;

    @Field({ nullable: true })
    PresenterPersonID: string | null;

    @Field(() => Int, { nullable: true })
    DurationMinutes: number | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    StartedAt: Date | null;

    @Field({ nullable: true })
    EndedAt: Date | null;

    @Field({ nullable: true })
    Outcome: string | null;

    @Field({ nullable: true })
    DeferredToMeetingID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Agenda Items
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingAgendaItemInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    ParentID?: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    TypeID?: string | null;

    @Field({ nullable: true })
    PresenterPersonID?: string | null;

    @Field(() => Int, { nullable: true })
    DurationMinutes?: number | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    StartedAt?: Date | null;

    @Field({ nullable: true })
    EndedAt?: Date | null;

    @Field({ nullable: true })
    Outcome?: string | null;

    @Field({ nullable: true })
    DeferredToMeetingID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Agenda Items
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingAgendaItemViewResult {
    @Field(() => [mjBizAppsTasksMeetingAgendaItem_])
    Results: mjBizAppsTasksMeetingAgendaItem_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingAgendaItem_)
export class mjBizAppsTasksMeetingAgendaItemResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingAgendaItemViewResult)
    async RunmjBizAppsTasksMeetingAgendaItemViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingAgendaItemViewResult)
    async RunmjBizAppsTasksMeetingAgendaItemViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingAgendaItemViewResult)
    async RunmjBizAppsTasksMeetingAgendaItemDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Agenda Items';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingAgendaItem_, { nullable: true })
    async mjBizAppsTasksMeetingAgendaItem(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingAgendaItem_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Agenda Items', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingAgendaItems')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Agenda Items', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Agenda Items', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingAgendaItem_)
    async CreatemjBizAppsTasksMeetingAgendaItem(
        @Arg('input', () => CreatemjBizAppsTasksMeetingAgendaItemInput) input: CreatemjBizAppsTasksMeetingAgendaItemInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Agenda Items', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingAgendaItem_)
    async UpdatemjBizAppsTasksMeetingAgendaItem(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingAgendaItemInput) input: UpdatemjBizAppsTasksMeetingAgendaItemInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Agenda Items', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingAgendaItem_)
    async DeletemjBizAppsTasksMeetingAgendaItem(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Agenda Items', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Attendees
//****************************************************************************
@ObjectType({ description: "Someone invited to a meeting: a person, or a guest by email address; their answer to the invitation; and whether they came. A meeting has exactly one Organizer row." })
export class mjBizAppsTasksMeetingAttendee_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The meeting the attendee is invited to."}) 
    @MaxLength(36)
    MeetingID?: string;
        
    @Field({nullable: true, description: "The person invited, when they are a Person. Either this or Email is set."}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true, description: "The person's MemberJunction user, when they have one, filled from the person's account. My meetings and the private-meeting filter use it."}) 
    @MaxLength(36)
    UserID?: string;
        
    @Field({nullable: true, description: "A guest's address, or the address a person's invitation goes to."}) 
    @MaxLength(255)
    Email?: string;
        
    @Field({nullable: true, description: "A guest's name."}) 
    @MaxLength(255)
    DisplayName?: string;
        
    @Field({nullable: true, description: "Organizer, Required or Optional. One Organizer row per meeting, kept in step with Meeting.OrganizerPersonID."}) 
    @MaxLength(20)
    Role?: string;
        
    @Field({nullable: true, description: "The answer to the invitation: None, Accepted, Tentative or Declined."}) 
    @MaxLength(20)
    ResponseStatus?: string;
        
    @Field({nullable: true, description: "When the invitation was answered."}) 
    RespondedAt?: Date;
        
    @Field({nullable: true, description: "Whether they came: Unknown, Present, Late, LeftEarly, Absent or Excused."}) 
    @MaxLength(20)
    AttendanceStatus?: string;
        
    @Field({nullable: true, description: "When they joined, from the live meeting or the video provider."}) 
    JoinedAt?: Date;
        
    @Field({nullable: true, description: "When they left."}) 
    LeftAt?: Date;
        
    @Field({nullable: true, description: "A note on their attendance, such as why someone is excused."}) 
    @MaxLength(500)
    Notes?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Meeting?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    User?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Attendees
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingAttendeeInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    PersonID: string | null;

    @Field({ nullable: true })
    UserID: string | null;

    @Field({ nullable: true })
    Email: string | null;

    @Field({ nullable: true })
    DisplayName: string | null;

    @Field({ nullable: true })
    Role?: string;

    @Field({ nullable: true })
    ResponseStatus?: string;

    @Field({ nullable: true })
    RespondedAt: Date | null;

    @Field({ nullable: true })
    AttendanceStatus?: string;

    @Field({ nullable: true })
    JoinedAt: Date | null;

    @Field({ nullable: true })
    LeftAt: Date | null;

    @Field({ nullable: true })
    Notes: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Attendees
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingAttendeeInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    PersonID?: string | null;

    @Field({ nullable: true })
    UserID?: string | null;

    @Field({ nullable: true })
    Email?: string | null;

    @Field({ nullable: true })
    DisplayName?: string | null;

    @Field({ nullable: true })
    Role?: string;

    @Field({ nullable: true })
    ResponseStatus?: string;

    @Field({ nullable: true })
    RespondedAt?: Date | null;

    @Field({ nullable: true })
    AttendanceStatus?: string;

    @Field({ nullable: true })
    JoinedAt?: Date | null;

    @Field({ nullable: true })
    LeftAt?: Date | null;

    @Field({ nullable: true })
    Notes?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Attendees
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingAttendeeViewResult {
    @Field(() => [mjBizAppsTasksMeetingAttendee_])
    Results: mjBizAppsTasksMeetingAttendee_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingAttendee_)
export class mjBizAppsTasksMeetingAttendeeResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingAttendeeViewResult)
    async RunmjBizAppsTasksMeetingAttendeeViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingAttendeeViewResult)
    async RunmjBizAppsTasksMeetingAttendeeViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingAttendeeViewResult)
    async RunmjBizAppsTasksMeetingAttendeeDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Attendees';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingAttendee_, { nullable: true })
    async mjBizAppsTasksMeetingAttendee(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingAttendee_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Attendees', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingAttendees')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Attendees', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Attendees', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingAttendee_)
    async CreatemjBizAppsTasksMeetingAttendee(
        @Arg('input', () => CreatemjBizAppsTasksMeetingAttendeeInput) input: CreatemjBizAppsTasksMeetingAttendeeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Attendees', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingAttendee_)
    async UpdatemjBizAppsTasksMeetingAttendee(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingAttendeeInput) input: UpdatemjBizAppsTasksMeetingAttendeeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Attendees', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingAttendee_)
    async DeletemjBizAppsTasksMeetingAttendee(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Attendees', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Decisions
//****************************************************************************
@ObjectType({ description: "A structured decision captured in a meeting, extracted from a transcript or authored manually, with ownership, visibility scope, lifecycle status, and transcript passage citation." })
export class mjBizAppsTasksMeetingDecision_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The meeting in which this decision was reached."}) 
    @MaxLength(36)
    MeetingID?: string;
        
    @Field({nullable: true, description: "Optional link to the meeting note from which this decision was extracted or published."}) 
    @MaxLength(36)
    MeetingNoteID?: string;
        
    @Field({nullable: true, description: "Optional link to the specific agenda item this decision resolved."}) 
    @MaxLength(36)
    AgendaItemID?: string;
        
    @Field({nullable: true, description: "Short scannable headline summarizing the decision."}) 
    @MaxLength(255)
    Title?: string;
        
    @Field({nullable: true, description: "Full statement of what was decided."}) 
    DecisionText?: string;
        
    @Field({nullable: true, description: "Optional context, trade-offs, or reasoning behind the decision."}) 
    Rationale?: string;
        
    @Field({nullable: true, description: "Optional BizApps Common Person accountable for executing or upholding this decision."}) 
    @MaxLength(36)
    OwnerPersonID?: string;
        
    @Field({nullable: true, description: "MJ: Users ID of the user who owns this private decision record or is accountable for it."}) 
    @MaxLength(36)
    OwnerUserID?: string;
        
    @Field({nullable: true, description: "Visibility scope of this decision: Private (default, visible only to OwnerUserID) or Shared (visible to meeting attendees)."}) 
    @MaxLength(20)
    Scope?: string;
        
    @Field({nullable: true, description: "Lifecycle status of the decision: Proposed, Confirmed, Superseded, or Revoked."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "UTC timestamp when the decision was made or confirmed."}) 
    DecidedAt?: Date;
        
    @Field({nullable: true, description: "Locator referencing the supporting transcript segment or timestamp range (for example t=00:14:22-00:15:08)."}) 
    @MaxLength(500)
    PassageRef?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Meeting?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    AgendaItem?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    OwnerPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    OwnerUser?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Decisions
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingDecisionInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    MeetingNoteID: string | null;

    @Field({ nullable: true })
    AgendaItemID: string | null;

    @Field({ nullable: true })
    Title?: string;

    @Field({ nullable: true })
    DecisionText?: string;

    @Field({ nullable: true })
    Rationale: string | null;

    @Field({ nullable: true })
    OwnerPersonID: string | null;

    @Field({ nullable: true })
    OwnerUserID: string | null;

    @Field({ nullable: true })
    Scope?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    DecidedAt: Date | null;

    @Field({ nullable: true })
    PassageRef: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Decisions
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingDecisionInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    MeetingNoteID?: string | null;

    @Field({ nullable: true })
    AgendaItemID?: string | null;

    @Field({ nullable: true })
    Title?: string;

    @Field({ nullable: true })
    DecisionText?: string;

    @Field({ nullable: true })
    Rationale?: string | null;

    @Field({ nullable: true })
    OwnerPersonID?: string | null;

    @Field({ nullable: true })
    OwnerUserID?: string | null;

    @Field({ nullable: true })
    Scope?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    DecidedAt?: Date | null;

    @Field({ nullable: true })
    PassageRef?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Decisions
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingDecisionViewResult {
    @Field(() => [mjBizAppsTasksMeetingDecision_])
    Results: mjBizAppsTasksMeetingDecision_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingDecision_)
export class mjBizAppsTasksMeetingDecisionResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingDecisionViewResult)
    async RunmjBizAppsTasksMeetingDecisionViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingDecisionViewResult)
    async RunmjBizAppsTasksMeetingDecisionViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingDecisionViewResult)
    async RunmjBizAppsTasksMeetingDecisionDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Decisions';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingDecision_, { nullable: true })
    async mjBizAppsTasksMeetingDecision(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingDecision_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Decisions', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingDecisions')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Decisions', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Decisions', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingDecision_)
    async CreatemjBizAppsTasksMeetingDecision(
        @Arg('input', () => CreatemjBizAppsTasksMeetingDecisionInput) input: CreatemjBizAppsTasksMeetingDecisionInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Decisions', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingDecision_)
    async UpdatemjBizAppsTasksMeetingDecision(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingDecisionInput) input: UpdatemjBizAppsTasksMeetingDecisionInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Decisions', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingDecision_)
    async DeletemjBizAppsTasksMeetingDecision(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Decisions', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Links
//****************************************************************************
@ObjectType({ description: "What a meeting or a series belongs to: any record of any entity, the way TaskLink ties a task to a record. Each new occurrence of a series copies the series' links." })
export class mjBizAppsTasksMeetingLink_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The meeting that belongs to the record. Either this or SeriesID is set."}) 
    @MaxLength(36)
    MeetingID?: string;
        
    @Field({nullable: true, description: "The series that belongs to the record. Either this or MeetingID is set."}) 
    @MaxLength(36)
    SeriesID?: string;
        
    @Field({nullable: true, description: "The entity of the record the meeting belongs to."}) 
    @MaxLength(36)
    EntityID?: string;
        
    @Field({nullable: true, description: "The record's primary key, as on TaskLink."}) 
    @MaxLength(450)
    RecordID?: string;
        
    @Field({nullable: true, description: "Why the meeting belongs to the record."}) 
    @MaxLength(500)
    Description?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Meeting?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Series?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Entity?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Links
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingLinkInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    MeetingID: string | null;

    @Field({ nullable: true })
    SeriesID: string | null;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Links
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingLinkInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    MeetingID?: string | null;

    @Field({ nullable: true })
    SeriesID?: string | null;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Links
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingLinkViewResult {
    @Field(() => [mjBizAppsTasksMeetingLink_])
    Results: mjBizAppsTasksMeetingLink_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingLink_)
export class mjBizAppsTasksMeetingLinkResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingLinkViewResult)
    async RunmjBizAppsTasksMeetingLinkViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingLinkViewResult)
    async RunmjBizAppsTasksMeetingLinkViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingLinkViewResult)
    async RunmjBizAppsTasksMeetingLinkDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Links';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingLink_, { nullable: true })
    async mjBizAppsTasksMeetingLink(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingLink_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Links', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingLinks')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Links', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Links', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingLink_)
    async CreatemjBizAppsTasksMeetingLink(
        @Arg('input', () => CreatemjBizAppsTasksMeetingLinkInput) input: CreatemjBizAppsTasksMeetingLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Links', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingLink_)
    async UpdatemjBizAppsTasksMeetingLink(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingLinkInput) input: UpdatemjBizAppsTasksMeetingLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Links', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingLink_)
    async DeletemjBizAppsTasksMeetingLink(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Links', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Notes
//****************************************************************************
@ObjectType({ description: "The record of what happened in a meeting, or on one of its agenda items: written by a person, or drafted by AI from a transcript with the tasks it proposes." })
export class mjBizAppsTasksMeetingNote_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The meeting the note is about."}) 
    @MaxLength(36)
    MeetingID?: string;
        
    @Field({nullable: true, description: "The agenda item the note is about, for a note on one item."}) 
    @MaxLength(36)
    AgendaItemID?: string;
        
    @Field({nullable: true, description: "Notes, Summary or Decision."}) 
    @MaxLength(20)
    Kind?: string;
        
    @Field({nullable: true, description: "The note's title."}) 
    @MaxLength(255)
    Title?: string;
        
    @Field({nullable: true, description: "The note, in Markdown."}) 
    Body?: string;
        
    @Field({nullable: true, description: "Manual for a person's note; AI for a draft from a transcript."}) 
    @MaxLength(20)
    Source?: string;
        
    @Field({nullable: true, description: "Draft or Final. Approving minutes is governance and stays with the app that owns it."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "The person who wrote the note, for a person's note."}) 
    @MaxLength(36)
    AuthorPersonID?: string;
        
    @Field({nullable: true, description: "The MJ: AI Prompt Runs record the draft came from, for an AI note."}) 
    @MaxLength(36)
    AIPromptRunID?: string;
        
    @Field({nullable: true, description: "JSON: the action items the notes propose, each with a title, an assignee, a due date, its agenda item, and the task's ID once a person accepted it. Nothing is filed without that approval."}) 
    ProposedTasks?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true, description: "Optional foreign key to an MJ: Artifacts (MJ Doc) record storing published canonical meeting minutes. Enables Category B hybrid authoring while preserving live MeetingNote.Body scratchpad and ProposedTasks JSON."}) 
    @MaxLength(36)
    ArtifactID?: string;
        
    @Field({nullable: true, description: "Visibility scope of this meeting note: Private (default, owned by an individual attendee) or Shared (published for all meeting attendees)."}) 
    @MaxLength(20)
    Scope?: string;
        
    @Field({nullable: true, description: "MJ: Users ID of the attendee who owns this private meeting note (or drafted it prior to publication)."}) 
    @MaxLength(36)
    OwnerUserID?: string;
        
    @Field({nullable: true, description: "Stable code of the TranscriptSourceBase plug-in that supplied the source transcript (for example TEAMS, ZOOM, GOOGLE_MEET, MJ_NOTETAKER, FILE, or PASTED)."}) 
    @MaxLength(50)
    TranscriptSourceCode?: string;
        
    @Field({nullable: true, description: "UTC timestamp when this meeting note was published to shared scope for meeting attendees."}) 
    PublishedAt?: Date;
        
    @Field({nullable: true, description: "MJ: Users ID of the organizer or administrator who published this meeting note to shared scope."}) 
    @MaxLength(36)
    PublishedByUserID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Meeting?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    AgendaItem?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    AuthorPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    AIPromptRun?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Artifact?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    OwnerUser?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    PublishedByUser?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Notes
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingNoteInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    AgendaItemID: string | null;

    @Field({ nullable: true })
    Kind?: string;

    @Field({ nullable: true })
    Title: string | null;

    @Field({ nullable: true })
    Body?: string;

    @Field({ nullable: true })
    Source?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    AuthorPersonID: string | null;

    @Field({ nullable: true })
    AIPromptRunID: string | null;

    @Field({ nullable: true })
    ProposedTasks: string | null;

    @Field({ nullable: true })
    ArtifactID: string | null;

    @Field({ nullable: true })
    Scope?: string;

    @Field({ nullable: true })
    OwnerUserID: string | null;

    @Field({ nullable: true })
    TranscriptSourceCode: string | null;

    @Field({ nullable: true })
    PublishedAt: Date | null;

    @Field({ nullable: true })
    PublishedByUserID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Notes
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingNoteInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    AgendaItemID?: string | null;

    @Field({ nullable: true })
    Kind?: string;

    @Field({ nullable: true })
    Title?: string | null;

    @Field({ nullable: true })
    Body?: string;

    @Field({ nullable: true })
    Source?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    AuthorPersonID?: string | null;

    @Field({ nullable: true })
    AIPromptRunID?: string | null;

    @Field({ nullable: true })
    ProposedTasks?: string | null;

    @Field({ nullable: true })
    ArtifactID?: string | null;

    @Field({ nullable: true })
    Scope?: string;

    @Field({ nullable: true })
    OwnerUserID?: string | null;

    @Field({ nullable: true })
    TranscriptSourceCode?: string | null;

    @Field({ nullable: true })
    PublishedAt?: Date | null;

    @Field({ nullable: true })
    PublishedByUserID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Notes
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingNoteViewResult {
    @Field(() => [mjBizAppsTasksMeetingNote_])
    Results: mjBizAppsTasksMeetingNote_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingNote_)
export class mjBizAppsTasksMeetingNoteResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingNoteViewResult)
    async RunmjBizAppsTasksMeetingNoteViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingNoteViewResult)
    async RunmjBizAppsTasksMeetingNoteViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingNoteViewResult)
    async RunmjBizAppsTasksMeetingNoteDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Notes';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingNote_, { nullable: true })
    async mjBizAppsTasksMeetingNote(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingNote_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Notes', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingNotes')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Notes', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Notes', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingNote_)
    async CreatemjBizAppsTasksMeetingNote(
        @Arg('input', () => CreatemjBizAppsTasksMeetingNoteInput) input: CreatemjBizAppsTasksMeetingNoteInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Notes', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingNote_)
    async UpdatemjBizAppsTasksMeetingNote(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingNoteInput) input: UpdatemjBizAppsTasksMeetingNoteInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Notes', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingNote_)
    async DeletemjBizAppsTasksMeetingNote(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Notes', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Series
//****************************************************************************
@ObjectType({ description: "A recurring meeting. Its occurrences are real Meeting rows, made ahead of time up to a horizon; each keeps its own agenda and attendance, and one can move or be cancelled without touching the rest." })
export class mjBizAppsTasksMeetingSeries_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The series' title. Each new occurrence starts with it."}) 
    @MaxLength(255)
    Name?: string;
        
    @Field({nullable: true, description: "The series' purpose, in Markdown. Each new occurrence starts with it."}) 
    Description?: string;
        
    @Field({nullable: true, description: "The meeting type each occurrence is made from."}) 
    @MaxLength(36)
    TypeID?: string;
        
    @Field({nullable: true, description: "The person who organizes the series. Each occurrence starts with them as its organizer."}) 
    @MaxLength(36)
    OrganizerPersonID?: string;
        
    @Field({nullable: true, description: "An RFC 5545 RRULE value, such as FREQ=WEEKLY;BYDAY=TU. Its UNTIL or COUNT ends the series."}) 
    @MaxLength(500)
    RecurrenceRule?: string;
        
    @Field({nullable: true, description: "The IANA time zone the rule is expanded in, such as America/Chicago, so a 9:00 meeting stays at 9:00 across daylight-saving changes."}) 
    @MaxLength(64)
    TimeZone?: string;
        
    @Field({nullable: true, description: "The rule's DTSTART: when the first occurrence starts."}) 
    FirstStartsAt?: Date;
        
    @Field(() => Int, {nullable: true, description: "How long each occurrence lasts. More than 0."}) 
    DurationMinutes?: number;
        
    @Field({nullable: true, description: "The location each new occurrence starts with: Virtual, InPerson, Hybrid or Phone."}) 
    @MaxLength(20)
    LocationType?: string;
        
    @Field({nullable: true, description: "The room or address each new occurrence starts with."}) 
    @MaxLength(500)
    Location?: string;
        
    @Field({nullable: true, description: "The video provider each new virtual occurrence is hosted on."}) 
    @MaxLength(36)
    VideoProviderID?: string;
        
    @Field({nullable: true, description: "The visibility each new occurrence starts with: Standard, or Private for its attendees only."}) 
    @MaxLength(20)
    Visibility?: string;
        
    @Field({nullable: true, description: "Active while occurrences are still made; Ended once the rule has run out; Cancelled when the series was stopped."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "Occurrences exist up to this point in time. The scheduled job and a save extend it."}) 
    MaterializedThrough?: Date;
        
    @Field({nullable: true, description: "The person who created the series, as Task.CreatedByPersonID."}) 
    @MaxLength(36)
    CreatedByPersonID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Type?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    OrganizerPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    VideoProvider?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    CreatedByPerson?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Series
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingSeriesInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    TypeID: string | null;

    @Field({ nullable: true })
    OrganizerPersonID?: string;

    @Field({ nullable: true })
    RecurrenceRule?: string;

    @Field({ nullable: true })
    TimeZone?: string;

    @Field({ nullable: true })
    FirstStartsAt?: Date;

    @Field(() => Int, { nullable: true })
    DurationMinutes?: number;

    @Field({ nullable: true })
    LocationType?: string;

    @Field({ nullable: true })
    Location: string | null;

    @Field({ nullable: true })
    VideoProviderID: string | null;

    @Field({ nullable: true })
    Visibility?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    MaterializedThrough: Date | null;

    @Field({ nullable: true })
    CreatedByPersonID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Series
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingSeriesInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    TypeID?: string | null;

    @Field({ nullable: true })
    OrganizerPersonID?: string;

    @Field({ nullable: true })
    RecurrenceRule?: string;

    @Field({ nullable: true })
    TimeZone?: string;

    @Field({ nullable: true })
    FirstStartsAt?: Date;

    @Field(() => Int, { nullable: true })
    DurationMinutes?: number;

    @Field({ nullable: true })
    LocationType?: string;

    @Field({ nullable: true })
    Location?: string | null;

    @Field({ nullable: true })
    VideoProviderID?: string | null;

    @Field({ nullable: true })
    Visibility?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    MaterializedThrough?: Date | null;

    @Field({ nullable: true })
    CreatedByPersonID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Series
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingSeriesViewResult {
    @Field(() => [mjBizAppsTasksMeetingSeries_])
    Results: mjBizAppsTasksMeetingSeries_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingSeries_)
export class mjBizAppsTasksMeetingSeriesResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingSeriesViewResult)
    async RunmjBizAppsTasksMeetingSeriesViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingSeriesViewResult)
    async RunmjBizAppsTasksMeetingSeriesViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingSeriesViewResult)
    async RunmjBizAppsTasksMeetingSeriesDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Series';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingSeries_, { nullable: true })
    async mjBizAppsTasksMeetingSeries(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingSeries_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Series', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingSeries')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Series', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Series', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingSeries_)
    async CreatemjBizAppsTasksMeetingSeries(
        @Arg('input', () => CreatemjBizAppsTasksMeetingSeriesInput) input: CreatemjBizAppsTasksMeetingSeriesInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Series', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingSeries_)
    async UpdatemjBizAppsTasksMeetingSeries(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingSeriesInput) input: UpdatemjBizAppsTasksMeetingSeriesInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Series', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingSeries_)
    async DeletemjBizAppsTasksMeetingSeries(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Series', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Series Attendees
//****************************************************************************
@ObjectType({ description: "Who each new occurrence of a series invites: a person, or a guest by email address. The organizer comes from the series itself." })
export class mjBizAppsTasksMeetingSeriesAttendee_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The series each new occurrence of which invites this attendee."}) 
    @MaxLength(36)
    SeriesID?: string;
        
    @Field({nullable: true, description: "The person invited, when they are a Person. Either this or Email is set."}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true, description: "The person's MemberJunction user, when they have one, filled from the person's account."}) 
    @MaxLength(36)
    UserID?: string;
        
    @Field({nullable: true, description: "A guest's address, or the address a person's invitation goes to."}) 
    @MaxLength(255)
    Email?: string;
        
    @Field({nullable: true, description: "A guest's name."}) 
    @MaxLength(255)
    DisplayName?: string;
        
    @Field({nullable: true, description: "Required or Optional. The organizer is the series' own."}) 
    @MaxLength(20)
    Role?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Series?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    User?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Series Attendees
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingSeriesAttendeeInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    SeriesID?: string;

    @Field({ nullable: true })
    PersonID: string | null;

    @Field({ nullable: true })
    UserID: string | null;

    @Field({ nullable: true })
    Email: string | null;

    @Field({ nullable: true })
    DisplayName: string | null;

    @Field({ nullable: true })
    Role?: string;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Series Attendees
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingSeriesAttendeeInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    SeriesID?: string;

    @Field({ nullable: true })
    PersonID?: string | null;

    @Field({ nullable: true })
    UserID?: string | null;

    @Field({ nullable: true })
    Email?: string | null;

    @Field({ nullable: true })
    DisplayName?: string | null;

    @Field({ nullable: true })
    Role?: string;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Series Attendees
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingSeriesAttendeeViewResult {
    @Field(() => [mjBizAppsTasksMeetingSeriesAttendee_])
    Results: mjBizAppsTasksMeetingSeriesAttendee_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingSeriesAttendee_)
export class mjBizAppsTasksMeetingSeriesAttendeeResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingSeriesAttendeeViewResult)
    async RunmjBizAppsTasksMeetingSeriesAttendeeViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingSeriesAttendeeViewResult)
    async RunmjBizAppsTasksMeetingSeriesAttendeeViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingSeriesAttendeeViewResult)
    async RunmjBizAppsTasksMeetingSeriesAttendeeDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Series Attendees';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingSeriesAttendee_, { nullable: true })
    async mjBizAppsTasksMeetingSeriesAttendee(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingSeriesAttendee_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Series Attendees', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingSeriesAttendees')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Series Attendees', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Series Attendees', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingSeriesAttendee_)
    async CreatemjBizAppsTasksMeetingSeriesAttendee(
        @Arg('input', () => CreatemjBizAppsTasksMeetingSeriesAttendeeInput) input: CreatemjBizAppsTasksMeetingSeriesAttendeeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Series Attendees', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingSeriesAttendee_)
    async UpdatemjBizAppsTasksMeetingSeriesAttendee(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingSeriesAttendeeInput) input: UpdatemjBizAppsTasksMeetingSeriesAttendeeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Series Attendees', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingSeriesAttendee_)
    async DeletemjBizAppsTasksMeetingSeriesAttendee(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Series Attendees', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Transcripts
//****************************************************************************
@ObjectType({ description: "A captured transcript for a meeting from any TranscriptSourceBase plug-in (Microsoft Teams, Zoom, Google Meet, MJ Notetaker, attached file, or pasted text), supporting chunked processing and RLS-scoped search." })
export class mjBizAppsTasksMeetingTranscript_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The meeting this transcript belongs to."}) 
    @MaxLength(36)
    MeetingID?: string;
        
    @Field({nullable: true, description: "Stable code identifying the transcript source plug-in (TEAMS, ZOOM, GOOGLE_MEET, MJ_NOTETAKER, FILE, or PASTED)."}) 
    @MaxLength(50)
    SourceCode?: string;
        
    @Field({nullable: true, description: "Provider-assigned external identifier for idempotent transcript ingestion and deduplication."}) 
    @MaxLength(255)
    ExternalTranscriptID?: string;
        
    @Field({nullable: true, description: "Optional MJ: Files record storing the raw transcript artifact (VTT, SRT, or plain text)."}) 
    @MaxLength(36)
    FileID?: string;
        
    @Field({nullable: true, description: "Optional soft reference to the MJ: Notetaker Sessions record that produced this transcript."}) 
    @MaxLength(36)
    NotetakerSessionID?: string;
        
    @Field({nullable: true, description: "MJ: Users ID of the attendee who fetched or captured this transcript."}) 
    @MaxLength(36)
    OwnerUserID?: string;
        
    @Field({nullable: true, description: "Visibility scope of this transcript: Private (default, owned by OwnerUserID) or Shared (visible to meeting attendees)."}) 
    @MaxLength(20)
    Scope?: string;
        
    @Field({nullable: true, description: "BCP-47 language code of the transcript content (for example en-US)."}) 
    @MaxLength(20)
    LanguageCode?: string;
        
    @Field({nullable: true, description: "Normalized plain-text transcript used for chunked summarization and scoped full-text/vector search."}) 
    FullText?: string;
        
    @Field({nullable: true, description: "JSON array of speaker-attributed timestamped transcript segments."}) 
    SegmentsJSON?: string;
        
    @Field(() => Int, {nullable: true, description: "Total character length of FullText for chunking budget and diagnostics."}) 
    CharacterCount?: number;
        
    @Field(() => Int, {nullable: true, description: "Number of processing chunks produced when summarizing a long transcript."}) 
    ChunkCount?: number;
        
    @Field({nullable: true, description: "UTC timestamp when the transcript was captured or ingested."}) 
    CapturedAt?: Date;
        
    @Field({nullable: true, description: "Ingestion status of this transcript record: Pending, Ready, or Failed."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "Diagnostic error message when transcript ingestion or normalization fails."}) 
    ErrorMessage?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Meeting?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    File?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    OwnerUser?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Transcripts
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingTranscriptInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    SourceCode?: string;

    @Field({ nullable: true })
    ExternalTranscriptID: string | null;

    @Field({ nullable: true })
    FileID: string | null;

    @Field({ nullable: true })
    NotetakerSessionID: string | null;

    @Field({ nullable: true })
    OwnerUserID: string | null;

    @Field({ nullable: true })
    Scope?: string;

    @Field({ nullable: true })
    LanguageCode: string | null;

    @Field({ nullable: true })
    FullText: string | null;

    @Field({ nullable: true })
    SegmentsJSON: string | null;

    @Field(() => Int, { nullable: true })
    CharacterCount: number | null;

    @Field(() => Int, { nullable: true })
    ChunkCount: number | null;

    @Field({ nullable: true })
    CapturedAt: Date | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    ErrorMessage: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Transcripts
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingTranscriptInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    MeetingID?: string;

    @Field({ nullable: true })
    SourceCode?: string;

    @Field({ nullable: true })
    ExternalTranscriptID?: string | null;

    @Field({ nullable: true })
    FileID?: string | null;

    @Field({ nullable: true })
    NotetakerSessionID?: string | null;

    @Field({ nullable: true })
    OwnerUserID?: string | null;

    @Field({ nullable: true })
    Scope?: string;

    @Field({ nullable: true })
    LanguageCode?: string | null;

    @Field({ nullable: true })
    FullText?: string | null;

    @Field({ nullable: true })
    SegmentsJSON?: string | null;

    @Field(() => Int, { nullable: true })
    CharacterCount?: number | null;

    @Field(() => Int, { nullable: true })
    ChunkCount?: number | null;

    @Field({ nullable: true })
    CapturedAt?: Date | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    ErrorMessage?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Transcripts
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingTranscriptViewResult {
    @Field(() => [mjBizAppsTasksMeetingTranscript_])
    Results: mjBizAppsTasksMeetingTranscript_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingTranscript_)
export class mjBizAppsTasksMeetingTranscriptResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingTranscriptViewResult)
    async RunmjBizAppsTasksMeetingTranscriptViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingTranscriptViewResult)
    async RunmjBizAppsTasksMeetingTranscriptViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingTranscriptViewResult)
    async RunmjBizAppsTasksMeetingTranscriptDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Transcripts';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingTranscript_, { nullable: true })
    async mjBizAppsTasksMeetingTranscript(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingTranscript_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Transcripts', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingTranscripts')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Transcripts', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Transcripts', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingTranscript_)
    async CreatemjBizAppsTasksMeetingTranscript(
        @Arg('input', () => CreatemjBizAppsTasksMeetingTranscriptInput) input: CreatemjBizAppsTasksMeetingTranscriptInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Transcripts', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingTranscript_)
    async UpdatemjBizAppsTasksMeetingTranscript(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingTranscriptInput) input: UpdatemjBizAppsTasksMeetingTranscriptInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Transcripts', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingTranscript_)
    async DeletemjBizAppsTasksMeetingTranscript(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Transcripts', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meeting Types
//****************************************************************************
@ObjectType({ description: "A kind of meeting: General, One-on-one, Team, Client, Review, or one an app adds. Carries the defaults a new meeting of the type starts with and its agenda template." })
export class mjBizAppsTasksMeetingType_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The type's display name. Unique."}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true, description: "A stable code apps refer to, as TaskType.Code. Unique."}) 
    @MaxLength(50)
    Code?: string;
        
    @Field({nullable: true, description: "What meetings of this type are for."}) 
    Description?: string;
        
    @Field({nullable: true, description: "Font Awesome icon class shown beside the type."}) 
    @MaxLength(100)
    IconClass?: string;
        
    @Field(() => Int, {nullable: true, description: "How long a new meeting of this type lasts unless the organizer says otherwise. More than 0."}) 
    DefaultDurationMinutes?: number;
        
    @Field({nullable: true, description: "The location a new meeting of this type starts with: Virtual, InPerson, Hybrid or Phone."}) 
    @MaxLength(20)
    DefaultLocationType?: string;
        
    @Field({nullable: true, description: "The video provider a new virtual meeting of this type is hosted on."}) 
    @MaxLength(36)
    DefaultVideoProviderID?: string;
        
    @Field({nullable: true, description: "The visibility a new meeting of this type starts with: Standard or Private."}) 
    @MaxLength(20)
    DefaultVisibility?: string;
        
    @Field({nullable: true, description: "JSON: the agenda a new meeting of this type starts with, as items with a title, an agenda item type code, a duration in minutes and sub-items."}) 
    AgendaTemplate?: string;
        
    @Field({nullable: true, description: "The MJ: AI Prompts record that drafts notes from a transcript for this type, instead of the shipped prompt."}) 
    @MaxLength(36)
    NotesPromptID?: string;
        
    @Field(() => Boolean, {nullable: true, description: "When false, the type is kept for existing meetings but not offered for new ones."}) 
    IsActive?: boolean;
        
    @Field(() => Int, {nullable: true, description: "Display order among types."}) 
    Sequence?: number;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    DefaultVideoProvider?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    NotesPrompt?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Types
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingTypeInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    IconClass: string | null;

    @Field(() => Int, { nullable: true })
    DefaultDurationMinutes: number | null;

    @Field({ nullable: true })
    DefaultLocationType: string | null;

    @Field({ nullable: true })
    DefaultVideoProviderID: string | null;

    @Field({ nullable: true })
    DefaultVisibility: string | null;

    @Field({ nullable: true })
    AgendaTemplate: string | null;

    @Field({ nullable: true })
    NotesPromptID: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meeting Types
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingTypeInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    IconClass?: string | null;

    @Field(() => Int, { nullable: true })
    DefaultDurationMinutes?: number | null;

    @Field({ nullable: true })
    DefaultLocationType?: string | null;

    @Field({ nullable: true })
    DefaultVideoProviderID?: string | null;

    @Field({ nullable: true })
    DefaultVisibility?: string | null;

    @Field({ nullable: true })
    AgendaTemplate?: string | null;

    @Field({ nullable: true })
    NotesPromptID?: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meeting Types
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingTypeViewResult {
    @Field(() => [mjBizAppsTasksMeetingType_])
    Results: mjBizAppsTasksMeetingType_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeetingType_)
export class mjBizAppsTasksMeetingTypeResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingTypeViewResult)
    async RunmjBizAppsTasksMeetingTypeViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingTypeViewResult)
    async RunmjBizAppsTasksMeetingTypeViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingTypeViewResult)
    async RunmjBizAppsTasksMeetingTypeDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meeting Types';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeetingType_, { nullable: true })
    async mjBizAppsTasksMeetingType(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeetingType_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meeting Types', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetingTypes')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meeting Types', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meeting Types', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeetingType_)
    async CreatemjBizAppsTasksMeetingType(
        @Arg('input', () => CreatemjBizAppsTasksMeetingTypeInput) input: CreatemjBizAppsTasksMeetingTypeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meeting Types', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeetingType_)
    async UpdatemjBizAppsTasksMeetingType(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingTypeInput) input: UpdatemjBizAppsTasksMeetingTypeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meeting Types', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeetingType_)
    async DeletemjBizAppsTasksMeetingType(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meeting Types', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Meetings
//****************************************************************************
@ObjectType({ description: "One meeting: a single occurrence with its own time, place, attendees, agenda, notes and follow-ups. An occurrence of a series points at its series and keeps the series' original slot as its name." })
export class mjBizAppsTasksMeeting_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The meeting's title, as Task.Name is a task's."}) 
    @MaxLength(255)
    Name?: string;
        
    @Field({nullable: true, description: "The meeting's purpose, in Markdown."}) 
    Description?: string;
        
    @Field({nullable: true, description: "The meeting type it was made from, which gave its defaults and agenda template."}) 
    @MaxLength(36)
    TypeID?: string;
        
    @Field({nullable: true, description: "The series this meeting is an occurrence of, when it is one."}) 
    @MaxLength(36)
    SeriesID?: string;
        
    @Field({nullable: true, description: "The series' original slot for this occurrence. It names the occurrence after it moves, so the series does not make it again. Set with SeriesID, empty without it."}) 
    OccurrenceStartsAt?: Date;
        
    @Field({nullable: true, description: "Draft, Scheduled, Postponed, InProgress, Completed or Cancelled. The server moves it forward: Draft to Scheduled to InProgress to Completed; Scheduled and Postponed either way; anything but Completed may be Cancelled."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "When the meeting is planned to start."}) 
    StartsAt?: Date;
        
    @Field({nullable: true, description: "When the meeting is planned to end. Later than StartsAt."}) 
    EndsAt?: Date;
        
    @Field({nullable: true, description: "The IANA time zone the meeting is planned in, such as America/Chicago. Display and recurrence use it. Defaults from the organizer's setting, else the business time zone."}) 
    @MaxLength(64)
    TimeZone?: string;
        
    @Field({nullable: true, description: "Virtual, InPerson, Hybrid or Phone."}) 
    @MaxLength(20)
    LocationType?: string;
        
    @Field({nullable: true, description: "A room or an address, for an in-person or hybrid meeting."}) 
    @MaxLength(500)
    Location?: string;
        
    @Field({nullable: true, description: "The video provider the meeting is hosted on, for a virtual or hybrid meeting."}) 
    @MaxLength(36)
    VideoProviderID?: string;
        
    @Field({nullable: true, description: "The provider's own ID for the meeting, kept to update or delete it there."}) 
    @MaxLength(255)
    VideoMeetingID?: string;
        
    @Field({nullable: true, description: "The link attendees join by, from the provider or typed in."}) 
    @MaxLength(1000)
    VideoJoinURL?: string;
        
    @Field({nullable: true, description: "Phone numbers and access codes for joining by phone."}) 
    @MaxLength(1000)
    DialInDetails?: string;
        
    @Field({nullable: true, description: "The person who organizes the meeting. Their calendar holds its event, and the meeting always has their attendee row."}) 
    @MaxLength(36)
    OrganizerPersonID?: string;
        
    @Field({nullable: true, description: "Standard: readable by anyone who reads meetings. Private: readable only by its attendees, the organizer included."}) 
    @MaxLength(20)
    Visibility?: string;
        
    @Field({nullable: true, description: "When the live meeting was started."}) 
    ActualStartedAt?: Date;
        
    @Field({nullable: true, description: "When the live meeting was ended."}) 
    ActualEndedAt?: Date;
        
    @Field({nullable: true, description: "When the meeting was cancelled. Stamped by the server with the status."}) 
    CancelledAt?: Date;
        
    @Field({nullable: true, description: "Why the meeting was cancelled, for its attendees."}) 
    @MaxLength(500)
    CancellationReason?: string;
        
    @Field({nullable: true, description: "Where the provider's recording can be watched."}) 
    @MaxLength(1000)
    VideoRecordingURL?: string;
        
    @Field({nullable: true, description: "The MJ: Files record holding the transcript, uploaded by a person or saved there by the provider's driver. A transcript is a file in MemberJunction's storage, never a URL a user typed."}) 
    @MaxLength(36)
    TranscriptFileID?: string;
        
    @Field({nullable: true, description: "The person who created the meeting, as Task.CreatedByPersonID."}) 
    @MaxLength(36)
    CreatedByPersonID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true, description: "Code-level transcript acquisition status for this meeting: Not Started, Pending, Fetching, Completed, Exhausted, or Failed."}) 
    @MaxLength(20)
    TranscriptFetchStatus?: string;
        
    @Field(() => Int, {nullable: true, description: "Number of automated transcript fetch attempts completed for this meeting. Must be non-negative."}) 
    TranscriptFetchAttempts?: number;
        
    @Field({nullable: true, description: "Scheduled UTC timestamp for the next bounded transcript fetch retry when TranscriptFetchStatus is Pending."}) 
    TranscriptNextRetryAt?: Date;
        
    @Field({nullable: true, description: "UTC timestamp of the most recent transcript fetch attempt."}) 
    TranscriptLastAttemptAt?: Date;
        
    @Field({nullable: true, description: "Diagnostic error message recorded when the most recent transcript fetch attempt failed."}) 
    TranscriptLastError?: string;
        
    @Field({nullable: true, description: "Optional soft reference to an MJ: Notetaker Sessions record capturing audio and transcript for this meeting."}) 
    @MaxLength(36)
    NotetakerSessionID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Type?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Series?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    VideoProvider?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    OrganizerPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    TranscriptFile?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    CreatedByPerson?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meetings
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksMeetingInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    TypeID: string | null;

    @Field({ nullable: true })
    SeriesID: string | null;

    @Field({ nullable: true })
    OccurrenceStartsAt: Date | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    StartsAt?: Date;

    @Field({ nullable: true })
    EndsAt?: Date;

    @Field({ nullable: true })
    TimeZone?: string;

    @Field({ nullable: true })
    LocationType?: string;

    @Field({ nullable: true })
    Location: string | null;

    @Field({ nullable: true })
    VideoProviderID: string | null;

    @Field({ nullable: true })
    VideoMeetingID: string | null;

    @Field({ nullable: true })
    VideoJoinURL: string | null;

    @Field({ nullable: true })
    DialInDetails: string | null;

    @Field({ nullable: true })
    OrganizerPersonID?: string;

    @Field({ nullable: true })
    Visibility?: string;

    @Field({ nullable: true })
    ActualStartedAt: Date | null;

    @Field({ nullable: true })
    ActualEndedAt: Date | null;

    @Field({ nullable: true })
    CancelledAt: Date | null;

    @Field({ nullable: true })
    CancellationReason: string | null;

    @Field({ nullable: true })
    VideoRecordingURL: string | null;

    @Field({ nullable: true })
    TranscriptFileID: string | null;

    @Field({ nullable: true })
    CreatedByPersonID: string | null;

    @Field({ nullable: true })
    TranscriptFetchStatus?: string;

    @Field(() => Int, { nullable: true })
    TranscriptFetchAttempts?: number;

    @Field({ nullable: true })
    TranscriptNextRetryAt: Date | null;

    @Field({ nullable: true })
    TranscriptLastAttemptAt: Date | null;

    @Field({ nullable: true })
    TranscriptLastError: string | null;

    @Field({ nullable: true })
    NotetakerSessionID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Meetings
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksMeetingInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    TypeID?: string | null;

    @Field({ nullable: true })
    SeriesID?: string | null;

    @Field({ nullable: true })
    OccurrenceStartsAt?: Date | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    StartsAt?: Date;

    @Field({ nullable: true })
    EndsAt?: Date;

    @Field({ nullable: true })
    TimeZone?: string;

    @Field({ nullable: true })
    LocationType?: string;

    @Field({ nullable: true })
    Location?: string | null;

    @Field({ nullable: true })
    VideoProviderID?: string | null;

    @Field({ nullable: true })
    VideoMeetingID?: string | null;

    @Field({ nullable: true })
    VideoJoinURL?: string | null;

    @Field({ nullable: true })
    DialInDetails?: string | null;

    @Field({ nullable: true })
    OrganizerPersonID?: string;

    @Field({ nullable: true })
    Visibility?: string;

    @Field({ nullable: true })
    ActualStartedAt?: Date | null;

    @Field({ nullable: true })
    ActualEndedAt?: Date | null;

    @Field({ nullable: true })
    CancelledAt?: Date | null;

    @Field({ nullable: true })
    CancellationReason?: string | null;

    @Field({ nullable: true })
    VideoRecordingURL?: string | null;

    @Field({ nullable: true })
    TranscriptFileID?: string | null;

    @Field({ nullable: true })
    CreatedByPersonID?: string | null;

    @Field({ nullable: true })
    TranscriptFetchStatus?: string;

    @Field(() => Int, { nullable: true })
    TranscriptFetchAttempts?: number;

    @Field({ nullable: true })
    TranscriptNextRetryAt?: Date | null;

    @Field({ nullable: true })
    TranscriptLastAttemptAt?: Date | null;

    @Field({ nullable: true })
    TranscriptLastError?: string | null;

    @Field({ nullable: true })
    NotetakerSessionID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Meetings
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksMeetingViewResult {
    @Field(() => [mjBizAppsTasksMeeting_])
    Results: mjBizAppsTasksMeeting_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksMeeting_)
export class mjBizAppsTasksMeetingResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksMeetingViewResult)
    async RunmjBizAppsTasksMeetingViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingViewResult)
    async RunmjBizAppsTasksMeetingViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksMeetingViewResult)
    async RunmjBizAppsTasksMeetingDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Meetings';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksMeeting_, { nullable: true })
    async mjBizAppsTasksMeeting(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksMeeting_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Meetings', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwMeetings')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Meetings', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Meetings', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksMeeting_)
    async CreatemjBizAppsTasksMeeting(
        @Arg('input', () => CreatemjBizAppsTasksMeetingInput) input: CreatemjBizAppsTasksMeetingInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Meetings', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksMeeting_)
    async UpdatemjBizAppsTasksMeeting(
        @Arg('input', () => UpdatemjBizAppsTasksMeetingInput) input: UpdatemjBizAppsTasksMeetingInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Meetings', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksMeeting_)
    async DeletemjBizAppsTasksMeeting(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Meetings', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Activities
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskActivity_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(50)
    ActivityType?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    PreviousValue?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    NewValue?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Activities
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskActivityInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    PersonID: string | null;

    @Field({ nullable: true })
    ActivityType?: string;

    @Field({ nullable: true })
    PreviousValue: string | null;

    @Field({ nullable: true })
    NewValue: string | null;

    @Field({ nullable: true })
    Description: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Activities
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskActivityInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    PersonID?: string | null;

    @Field({ nullable: true })
    ActivityType?: string;

    @Field({ nullable: true })
    PreviousValue?: string | null;

    @Field({ nullable: true })
    NewValue?: string | null;

    @Field({ nullable: true })
    Description?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Activities
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskActivityViewResult {
    @Field(() => [mjBizAppsTasksTaskActivity_])
    Results: mjBizAppsTasksTaskActivity_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskActivity_)
export class mjBizAppsTasksTaskActivityResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskActivityViewResult)
    async RunmjBizAppsTasksTaskActivityViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskActivityViewResult)
    async RunmjBizAppsTasksTaskActivityViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskActivityViewResult)
    async RunmjBizAppsTasksTaskActivityDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Activities';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskActivity_, { nullable: true })
    async mjBizAppsTasksTaskActivity(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskActivity_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Activities', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskActivities')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Activities', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Activities', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskActivity_)
    async CreatemjBizAppsTasksTaskActivity(
        @Arg('input', () => CreatemjBizAppsTasksTaskActivityInput) input: CreatemjBizAppsTasksTaskActivityInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Activities', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskActivity_)
    async UpdatemjBizAppsTasksTaskActivity(
        @Arg('input', () => UpdatemjBizAppsTasksTaskActivityInput) input: UpdatemjBizAppsTasksTaskActivityInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Activities', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskActivity_)
    async DeletemjBizAppsTasksTaskActivity(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Activities', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Agent Runs
//****************************************************************************
@ObjectType({ description: "Links a task to a MemberJunction AI Agent Run so agent effort (runs, tokens, cost, wall-clock duration) is attributed alongside human time." })
export class mjBizAppsTasksTaskAgentRun_ {
    @Field({description: "Primary key for the task agent run link."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The task the AI agent run contributed to."}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true, description: "The MemberJunction AI Agent Run linked to the task."}) 
    @MaxLength(36)
    AIAgentRunID?: string;
        
    @Field({nullable: true, description: "How the agent run contributed to the task: Executed, Assisted, Reviewed, Planned, or Triaged."}) 
    @MaxLength(30)
    Role?: string;
        
    @Field({nullable: true, description: "Optional notes describing what the agent run did for the task."}) 
    Notes?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    AIAgentRun?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Agent Runs
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskAgentRunInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AIAgentRunID?: string;

    @Field({ nullable: true })
    Role?: string;

    @Field({ nullable: true })
    Notes: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Agent Runs
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskAgentRunInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AIAgentRunID?: string;

    @Field({ nullable: true })
    Role?: string;

    @Field({ nullable: true })
    Notes?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Agent Runs
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskAgentRunViewResult {
    @Field(() => [mjBizAppsTasksTaskAgentRun_])
    Results: mjBizAppsTasksTaskAgentRun_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskAgentRun_)
export class mjBizAppsTasksTaskAgentRunResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskAgentRunViewResult)
    async RunmjBizAppsTasksTaskAgentRunViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskAgentRunViewResult)
    async RunmjBizAppsTasksTaskAgentRunViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskAgentRunViewResult)
    async RunmjBizAppsTasksTaskAgentRunDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Agent Runs';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskAgentRun_, { nullable: true })
    async mjBizAppsTasksTaskAgentRun(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskAgentRun_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Agent Runs', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskAgentRuns')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Agent Runs', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Agent Runs', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskAgentRun_)
    async CreatemjBizAppsTasksTaskAgentRun(
        @Arg('input', () => CreatemjBizAppsTasksTaskAgentRunInput) input: CreatemjBizAppsTasksTaskAgentRunInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Agent Runs', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskAgentRun_)
    async UpdatemjBizAppsTasksTaskAgentRun(
        @Arg('input', () => UpdatemjBizAppsTasksTaskAgentRunInput) input: UpdatemjBizAppsTasksTaskAgentRunInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Agent Runs', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskAgentRun_)
    async DeletemjBizAppsTasksTaskAgentRun(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Agent Runs', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Assignments
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskAssignment_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    AssigneeEntityID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(450)
    AssigneeRecordID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    RoleID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    RoleNotes?: string;
        
    @Field({nullable: true}) 
    @MaxLength(50)
    Status?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    AssignedByPersonID?: string;
        
    @Field({nullable: true}) 
    AssignedAt?: Date;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    AssigneeEntity?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Role?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    AssignedByPerson?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Assignments
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskAssignmentInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AssigneeEntityID?: string;

    @Field({ nullable: true })
    AssigneeRecordID?: string;

    @Field({ nullable: true })
    RoleID: string | null;

    @Field({ nullable: true })
    RoleNotes: string | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    AssignedByPersonID: string | null;

    @Field({ nullable: true })
    AssignedAt?: Date;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Assignments
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskAssignmentInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AssigneeEntityID?: string;

    @Field({ nullable: true })
    AssigneeRecordID?: string;

    @Field({ nullable: true })
    RoleID?: string | null;

    @Field({ nullable: true })
    RoleNotes?: string | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    AssignedByPersonID?: string | null;

    @Field({ nullable: true })
    AssignedAt?: Date;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Assignments
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskAssignmentViewResult {
    @Field(() => [mjBizAppsTasksTaskAssignment_])
    Results: mjBizAppsTasksTaskAssignment_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskAssignment_)
export class mjBizAppsTasksTaskAssignmentResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskAssignmentViewResult)
    async RunmjBizAppsTasksTaskAssignmentViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskAssignmentViewResult)
    async RunmjBizAppsTasksTaskAssignmentViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskAssignmentViewResult)
    async RunmjBizAppsTasksTaskAssignmentDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Assignments';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskAssignment_, { nullable: true })
    async mjBizAppsTasksTaskAssignment(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskAssignment_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Assignments', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskAssignments')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Assignments', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Assignments', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskAssignment_)
    async CreatemjBizAppsTasksTaskAssignment(
        @Arg('input', () => CreatemjBizAppsTasksTaskAssignmentInput) input: CreatemjBizAppsTasksTaskAssignmentInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Assignments', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskAssignment_)
    async UpdatemjBizAppsTasksTaskAssignment(
        @Arg('input', () => UpdatemjBizAppsTasksTaskAssignmentInput) input: UpdatemjBizAppsTasksTaskAssignmentInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Assignments', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskAssignment_)
    async DeletemjBizAppsTasksTaskAssignment(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Assignments', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Categories
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskCategory_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Name?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    ParentID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(20)
    ColorCode?: string;
        
    @Field(() => Int, {nullable: true}) 
    Sequence?: number;
        
    @Field(() => Boolean, {nullable: true}) 
    IsActive?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true, description: "Optional scoping Organization for this category. NULL indicates a shared/global category available across all organizations."}) 
    @MaxLength(36)
    OrganizationID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Parent?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Organization?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    RootParentID?: string;
        
    @Field(() => Int, {nullable: true}) 
    ParentIDDepth?: number;
        
    @Field({nullable: true}) 
    ParentIDPath?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    ParentIDIsLeaf?: boolean;
        
    @Field(() => Int, {nullable: true}) 
    ParentIDChildCount?: number;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Categories
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskCategoryInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    ParentID: string | null;

    @Field({ nullable: true })
    ColorCode: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    OrganizationID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Categories
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskCategoryInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    ParentID?: string | null;

    @Field({ nullable: true })
    ColorCode?: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    OrganizationID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Categories
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskCategoryViewResult {
    @Field(() => [mjBizAppsTasksTaskCategory_])
    Results: mjBizAppsTasksTaskCategory_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskCategory_)
export class mjBizAppsTasksTaskCategoryResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskCategoryViewResult)
    async RunmjBizAppsTasksTaskCategoryViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskCategoryViewResult)
    async RunmjBizAppsTasksTaskCategoryViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskCategoryViewResult)
    async RunmjBizAppsTasksTaskCategoryDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Categories';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskCategory_, { nullable: true })
    async mjBizAppsTasksTaskCategory(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskCategory_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Categories', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskCategories')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Categories', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Categories', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskCategory_)
    async CreatemjBizAppsTasksTaskCategory(
        @Arg('input', () => CreatemjBizAppsTasksTaskCategoryInput) input: CreatemjBizAppsTasksTaskCategoryInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Categories', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskCategory_)
    async UpdatemjBizAppsTasksTaskCategory(
        @Arg('input', () => UpdatemjBizAppsTasksTaskCategoryInput) input: UpdatemjBizAppsTasksTaskCategoryInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Categories', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskCategory_)
    async DeletemjBizAppsTasksTaskCategory(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Categories', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Check Ins
//****************************************************************************
@ObjectType({ description: "Structured periodic progress check-ins for tasks and measurable deliverables, authored by users or AI agents." })
export class mjBizAppsTasksTaskCheckIn_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The measurable task or deliverable this check-in updates."}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true, description: "Optional Person record who authored or approved the check-in."}) 
    @MaxLength(36)
    AuthorPersonID?: string;
        
    @Field({nullable: true, description: "Optional MemberJunction User who authored or submitted the check-in."}) 
    @MaxLength(36)
    AuthorUserID?: string;
        
    @Field({nullable: true, description: "Optional AI Agent (e.g., Chief of Staff) that synthesized and recorded this check-in."}) 
    @MaxLength(36)
    ReportedByAIAgentID?: string;
        
    @Field({nullable: true, description: "Timestamp when the check-in occurred."}) 
    CheckInAt?: Date;
        
    @Field({nullable: true, description: "Health status reported at check-in: OnTrack, AtRisk, OffTrack, Completed, or Paused."}) 
    @MaxLength(20)
    HealthStatus?: string;
        
    @Field(() => Int, {nullable: true, description: "Confidence score (0-100) reported at the time of check-in."}) 
    ConfidenceScore?: number;
        
    @Field(() => Float, {nullable: true, description: "Metric value prior to this check-in."}) 
    PreviousValue?: number;
        
    @Field(() => Float, {nullable: true, description: "Updated metric value reported in this check-in."}) 
    NewValue?: number;
        
    @Field(() => Int, {nullable: true, description: "Percent complete (0-100) reported or computed in this check-in."}) 
    PercentComplete?: number;
        
    @Field({nullable: true, description: "Narrative summary of accomplishments and status since the last check-in."}) 
    Summary?: string;
        
    @Field({nullable: true, description: "Risks, impediments, or cross-team blockers surfaced during the check-in."}) 
    Blockers?: string;
        
    @Field({nullable: true, description: "Planned next steps and commitments before the next check-in."}) 
    NextSteps?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    AuthorPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    AuthorUser?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    ReportedByAIAgent?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Check Ins
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskCheckInInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AuthorPersonID: string | null;

    @Field({ nullable: true })
    AuthorUserID: string | null;

    @Field({ nullable: true })
    ReportedByAIAgentID: string | null;

    @Field({ nullable: true })
    CheckInAt?: Date;

    @Field({ nullable: true })
    HealthStatus?: string;

    @Field(() => Int, { nullable: true })
    ConfidenceScore: number | null;

    @Field(() => Float, { nullable: true })
    PreviousValue: number | null;

    @Field(() => Float, { nullable: true })
    NewValue: number | null;

    @Field(() => Int, { nullable: true })
    PercentComplete: number | null;

    @Field({ nullable: true })
    Summary?: string;

    @Field({ nullable: true })
    Blockers: string | null;

    @Field({ nullable: true })
    NextSteps: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Check Ins
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskCheckInInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AuthorPersonID?: string | null;

    @Field({ nullable: true })
    AuthorUserID?: string | null;

    @Field({ nullable: true })
    ReportedByAIAgentID?: string | null;

    @Field({ nullable: true })
    CheckInAt?: Date;

    @Field({ nullable: true })
    HealthStatus?: string;

    @Field(() => Int, { nullable: true })
    ConfidenceScore?: number | null;

    @Field(() => Float, { nullable: true })
    PreviousValue?: number | null;

    @Field(() => Float, { nullable: true })
    NewValue?: number | null;

    @Field(() => Int, { nullable: true })
    PercentComplete?: number | null;

    @Field({ nullable: true })
    Summary?: string;

    @Field({ nullable: true })
    Blockers?: string | null;

    @Field({ nullable: true })
    NextSteps?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Check Ins
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskCheckInViewResult {
    @Field(() => [mjBizAppsTasksTaskCheckIn_])
    Results: mjBizAppsTasksTaskCheckIn_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskCheckIn_)
export class mjBizAppsTasksTaskCheckInResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskCheckInViewResult)
    async RunmjBizAppsTasksTaskCheckInViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskCheckInViewResult)
    async RunmjBizAppsTasksTaskCheckInViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskCheckInViewResult)
    async RunmjBizAppsTasksTaskCheckInDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Check Ins';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskCheckIn_, { nullable: true })
    async mjBizAppsTasksTaskCheckIn(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskCheckIn_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Check Ins', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskCheckIns')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Check Ins', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Check Ins', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskCheckIn_)
    async CreatemjBizAppsTasksTaskCheckIn(
        @Arg('input', () => CreatemjBizAppsTasksTaskCheckInInput) input: CreatemjBizAppsTasksTaskCheckInInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Check Ins', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskCheckIn_)
    async UpdatemjBizAppsTasksTaskCheckIn(
        @Arg('input', () => UpdatemjBizAppsTasksTaskCheckInInput) input: UpdatemjBizAppsTasksTaskCheckInInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Check Ins', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskCheckIn_)
    async DeletemjBizAppsTasksTaskCheckIn(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Check Ins', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Comments
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskComment_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    ParentID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true}) 
    Content?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    IsEdited?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    RootParentID?: string;
        
    @Field(() => Int, {nullable: true}) 
    ParentIDDepth?: number;
        
    @Field({nullable: true}) 
    ParentIDPath?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    ParentIDIsLeaf?: boolean;
        
    @Field(() => Int, {nullable: true}) 
    ParentIDChildCount?: number;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Comments
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskCommentInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    ParentID: string | null;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    Content?: string;

    @Field(() => Boolean, { nullable: true })
    IsEdited?: boolean;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Comments
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskCommentInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    ParentID?: string | null;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    Content?: string;

    @Field(() => Boolean, { nullable: true })
    IsEdited?: boolean;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Comments
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskCommentViewResult {
    @Field(() => [mjBizAppsTasksTaskComment_])
    Results: mjBizAppsTasksTaskComment_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskComment_)
export class mjBizAppsTasksTaskCommentResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskCommentViewResult)
    async RunmjBizAppsTasksTaskCommentViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskCommentViewResult)
    async RunmjBizAppsTasksTaskCommentViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskCommentViewResult)
    async RunmjBizAppsTasksTaskCommentDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Comments';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskComment_, { nullable: true })
    async mjBizAppsTasksTaskComment(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskComment_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Comments', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskComments')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Comments', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Comments', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskComment_)
    async CreatemjBizAppsTasksTaskComment(
        @Arg('input', () => CreatemjBizAppsTasksTaskCommentInput) input: CreatemjBizAppsTasksTaskCommentInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Comments', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskComment_)
    async UpdatemjBizAppsTasksTaskComment(
        @Arg('input', () => UpdatemjBizAppsTasksTaskCommentInput) input: UpdatemjBizAppsTasksTaskCommentInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Comments', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskComment_)
    async DeletemjBizAppsTasksTaskComment(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Comments', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Decision Outcomes
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskDecisionOutcome_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "Human-readable outcome label (e.g. Approved, Rejected, Approved With Conditions)."}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true, description: "Stable machine code for the outcome, used by orchestration code to map outcome to task status (e.g. Approved, Rejected, ApprovedWithConditions)."}) 
    @MaxLength(50)
    Code?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field(() => Int, {nullable: true, description: "Display ordering for the outcome in decision pickers."}) 
    Sequence?: number;
        
    @Field(() => Boolean, {nullable: true, description: "When 1, recording this outcome closes the approval (terminal). When 0, the decision is interim and the task remains open."}) 
    IsTerminal?: boolean;
        
    @Field(() => Boolean, {nullable: true, description: "When 0, the outcome is hidden from new decision pickers but preserved on historical decisions."}) 
    IsActive?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Decision Outcomes
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskDecisionOutcomeInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => Boolean, { nullable: true })
    IsTerminal?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Decision Outcomes
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskDecisionOutcomeInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => Boolean, { nullable: true })
    IsTerminal?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Decision Outcomes
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskDecisionOutcomeViewResult {
    @Field(() => [mjBizAppsTasksTaskDecisionOutcome_])
    Results: mjBizAppsTasksTaskDecisionOutcome_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskDecisionOutcome_)
export class mjBizAppsTasksTaskDecisionOutcomeResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskDecisionOutcomeViewResult)
    async RunmjBizAppsTasksTaskDecisionOutcomeViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskDecisionOutcomeViewResult)
    async RunmjBizAppsTasksTaskDecisionOutcomeViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskDecisionOutcomeViewResult)
    async RunmjBizAppsTasksTaskDecisionOutcomeDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Decision Outcomes';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskDecisionOutcome_, { nullable: true })
    async mjBizAppsTasksTaskDecisionOutcome(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskDecisionOutcome_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Decision Outcomes', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskDecisionOutcomes')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Decision Outcomes', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Decision Outcomes', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskDecisionOutcome_)
    async CreatemjBizAppsTasksTaskDecisionOutcome(
        @Arg('input', () => CreatemjBizAppsTasksTaskDecisionOutcomeInput) input: CreatemjBizAppsTasksTaskDecisionOutcomeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Decision Outcomes', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskDecisionOutcome_)
    async UpdatemjBizAppsTasksTaskDecisionOutcome(
        @Arg('input', () => UpdatemjBizAppsTasksTaskDecisionOutcomeInput) input: UpdatemjBizAppsTasksTaskDecisionOutcomeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Decision Outcomes', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskDecisionOutcome_)
    async DeletemjBizAppsTasksTaskDecisionOutcome(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Decision Outcomes', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Decisions
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskDecision_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The task this decision was recorded against."}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true, description: "The decision outcome (FK to TaskDecisionOutcome)."}) 
    @MaxLength(36)
    OutcomeID?: string;
        
    @Field({nullable: true, description: "The Person who made the decision."}) 
    @MaxLength(36)
    DecidedByPersonID?: string;
        
    @Field({nullable: true, description: "When the decision was recorded."}) 
    DecidedAt?: Date;
        
    @Field({nullable: true, description: "Free-text rationale or conditions attached to the decision."}) 
    DecisionNotes?: string;
        
    @Field({nullable: true, description: "Optional link to the specific TaskAssignment this decision belongs to, for per-assignee decisions in multi-approver flows. Null for a task-level decision."}) 
    @MaxLength(36)
    TaskAssignmentID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Outcome?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    DecidedByPerson?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Decisions
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskDecisionInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    OutcomeID?: string;

    @Field({ nullable: true })
    DecidedByPersonID: string | null;

    @Field({ nullable: true })
    DecidedAt?: Date;

    @Field({ nullable: true })
    DecisionNotes: string | null;

    @Field({ nullable: true })
    TaskAssignmentID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Decisions
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskDecisionInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    OutcomeID?: string;

    @Field({ nullable: true })
    DecidedByPersonID?: string | null;

    @Field({ nullable: true })
    DecidedAt?: Date;

    @Field({ nullable: true })
    DecisionNotes?: string | null;

    @Field({ nullable: true })
    TaskAssignmentID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Decisions
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskDecisionViewResult {
    @Field(() => [mjBizAppsTasksTaskDecision_])
    Results: mjBizAppsTasksTaskDecision_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskDecision_)
export class mjBizAppsTasksTaskDecisionResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskDecisionViewResult)
    async RunmjBizAppsTasksTaskDecisionViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskDecisionViewResult)
    async RunmjBizAppsTasksTaskDecisionViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskDecisionViewResult)
    async RunmjBizAppsTasksTaskDecisionDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Decisions';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskDecision_, { nullable: true })
    async mjBizAppsTasksTaskDecision(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskDecision_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Decisions', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskDecisions')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Decisions', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Decisions', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskDecision_)
    async CreatemjBizAppsTasksTaskDecision(
        @Arg('input', () => CreatemjBizAppsTasksTaskDecisionInput) input: CreatemjBizAppsTasksTaskDecisionInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Decisions', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskDecision_)
    async UpdatemjBizAppsTasksTaskDecision(
        @Arg('input', () => UpdatemjBizAppsTasksTaskDecisionInput) input: UpdatemjBizAppsTasksTaskDecisionInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Decisions', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskDecision_)
    async DeletemjBizAppsTasksTaskDecision(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Decisions', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Dependencies
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskDependency_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    DependsOnTaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(50)
    DependencyType?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    DependsOnTask?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Dependencies
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskDependencyInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    DependsOnTaskID?: string;

    @Field({ nullable: true })
    DependencyType?: string;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Dependencies
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskDependencyInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    DependsOnTaskID?: string;

    @Field({ nullable: true })
    DependencyType?: string;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Dependencies
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskDependencyViewResult {
    @Field(() => [mjBizAppsTasksTaskDependency_])
    Results: mjBizAppsTasksTaskDependency_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskDependency_)
export class mjBizAppsTasksTaskDependencyResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskDependencyViewResult)
    async RunmjBizAppsTasksTaskDependencyViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskDependencyViewResult)
    async RunmjBizAppsTasksTaskDependencyViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskDependencyViewResult)
    async RunmjBizAppsTasksTaskDependencyDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Dependencies';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskDependency_, { nullable: true })
    async mjBizAppsTasksTaskDependency(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskDependency_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Dependencies', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskDependencies')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Dependencies', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Dependencies', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskDependency_)
    async CreatemjBizAppsTasksTaskDependency(
        @Arg('input', () => CreatemjBizAppsTasksTaskDependencyInput) input: CreatemjBizAppsTasksTaskDependencyInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Dependencies', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskDependency_)
    async UpdatemjBizAppsTasksTaskDependency(
        @Arg('input', () => UpdatemjBizAppsTasksTaskDependencyInput) input: UpdatemjBizAppsTasksTaskDependencyInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Dependencies', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskDependency_)
    async DeletemjBizAppsTasksTaskDependency(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Dependencies', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Links
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskLink_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    EntityID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(450)
    RecordID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(500)
    Description?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Entity?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Links
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskLinkInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Links
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskLinkInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Links
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskLinkViewResult {
    @Field(() => [mjBizAppsTasksTaskLink_])
    Results: mjBizAppsTasksTaskLink_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskLink_)
export class mjBizAppsTasksTaskLinkResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskLinkViewResult)
    async RunmjBizAppsTasksTaskLinkViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskLinkViewResult)
    async RunmjBizAppsTasksTaskLinkViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskLinkViewResult)
    async RunmjBizAppsTasksTaskLinkDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Links';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskLink_, { nullable: true })
    async mjBizAppsTasksTaskLink(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskLink_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Links', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskLinks')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Links', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Links', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskLink_)
    async CreatemjBizAppsTasksTaskLink(
        @Arg('input', () => CreatemjBizAppsTasksTaskLinkInput) input: CreatemjBizAppsTasksTaskLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Links', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskLink_)
    async UpdatemjBizAppsTasksTaskLink(
        @Arg('input', () => UpdatemjBizAppsTasksTaskLinkInput) input: UpdatemjBizAppsTasksTaskLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Links', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskLink_)
    async DeletemjBizAppsTasksTaskLink(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Links', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Notification Configs
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskNotificationConfig_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskTypeID?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    OverdueNotificationsEnabled?: boolean;
        
    @Field(() => Int, {nullable: true}) 
    OverdueGracePeriodHours?: number;
        
    @Field(() => Int, {nullable: true}) 
    OverdueRepeatIntervalHours?: number;
        
    @Field(() => Boolean, {nullable: true}) 
    NotifyAssignees?: boolean;
        
    @Field(() => Boolean, {nullable: true}) 
    NotifyCreator?: boolean;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    OverdueActionID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    TaskType?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OverdueAction?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Notification Configs
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskNotificationConfigInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskTypeID: string | null;

    @Field(() => Boolean, { nullable: true })
    OverdueNotificationsEnabled?: boolean;

    @Field(() => Int, { nullable: true })
    OverdueGracePeriodHours?: number;

    @Field(() => Int, { nullable: true })
    OverdueRepeatIntervalHours: number | null;

    @Field(() => Boolean, { nullable: true })
    NotifyAssignees?: boolean;

    @Field(() => Boolean, { nullable: true })
    NotifyCreator?: boolean;

    @Field({ nullable: true })
    OverdueActionID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Notification Configs
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskNotificationConfigInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskTypeID?: string | null;

    @Field(() => Boolean, { nullable: true })
    OverdueNotificationsEnabled?: boolean;

    @Field(() => Int, { nullable: true })
    OverdueGracePeriodHours?: number;

    @Field(() => Int, { nullable: true })
    OverdueRepeatIntervalHours?: number | null;

    @Field(() => Boolean, { nullable: true })
    NotifyAssignees?: boolean;

    @Field(() => Boolean, { nullable: true })
    NotifyCreator?: boolean;

    @Field({ nullable: true })
    OverdueActionID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Notification Configs
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskNotificationConfigViewResult {
    @Field(() => [mjBizAppsTasksTaskNotificationConfig_])
    Results: mjBizAppsTasksTaskNotificationConfig_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskNotificationConfig_)
export class mjBizAppsTasksTaskNotificationConfigResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskNotificationConfigViewResult)
    async RunmjBizAppsTasksTaskNotificationConfigViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskNotificationConfigViewResult)
    async RunmjBizAppsTasksTaskNotificationConfigViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskNotificationConfigViewResult)
    async RunmjBizAppsTasksTaskNotificationConfigDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Notification Configs';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskNotificationConfig_, { nullable: true })
    async mjBizAppsTasksTaskNotificationConfig(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskNotificationConfig_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Notification Configs', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskNotificationConfigs')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Notification Configs', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Notification Configs', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskNotificationConfig_)
    async CreatemjBizAppsTasksTaskNotificationConfig(
        @Arg('input', () => CreatemjBizAppsTasksTaskNotificationConfigInput) input: CreatemjBizAppsTasksTaskNotificationConfigInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Notification Configs', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskNotificationConfig_)
    async UpdatemjBizAppsTasksTaskNotificationConfig(
        @Arg('input', () => UpdatemjBizAppsTasksTaskNotificationConfigInput) input: UpdatemjBizAppsTasksTaskNotificationConfigInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Notification Configs', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskNotificationConfig_)
    async DeletemjBizAppsTasksTaskNotificationConfig(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Notification Configs', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Notification Logs
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskNotificationLog_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(50)
    NotificationType?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    NotifiedUserID?: string;
        
    @Field({nullable: true}) 
    NotifiedAt?: Date;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    NotifiedUser?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Notification Logs
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskNotificationLogInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    NotificationType?: string;

    @Field({ nullable: true })
    NotifiedUserID?: string;

    @Field({ nullable: true })
    NotifiedAt?: Date;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Notification Logs
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskNotificationLogInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    NotificationType?: string;

    @Field({ nullable: true })
    NotifiedUserID?: string;

    @Field({ nullable: true })
    NotifiedAt?: Date;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Notification Logs
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskNotificationLogViewResult {
    @Field(() => [mjBizAppsTasksTaskNotificationLog_])
    Results: mjBizAppsTasksTaskNotificationLog_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskNotificationLog_)
export class mjBizAppsTasksTaskNotificationLogResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskNotificationLogViewResult)
    async RunmjBizAppsTasksTaskNotificationLogViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskNotificationLogViewResult)
    async RunmjBizAppsTasksTaskNotificationLogViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskNotificationLogViewResult)
    async RunmjBizAppsTasksTaskNotificationLogDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Notification Logs';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskNotificationLog_, { nullable: true })
    async mjBizAppsTasksTaskNotificationLog(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskNotificationLog_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Notification Logs', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskNotificationLogs')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Notification Logs', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Notification Logs', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskNotificationLog_)
    async CreatemjBizAppsTasksTaskNotificationLog(
        @Arg('input', () => CreatemjBizAppsTasksTaskNotificationLogInput) input: CreatemjBizAppsTasksTaskNotificationLogInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Notification Logs', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskNotificationLog_)
    async UpdatemjBizAppsTasksTaskNotificationLog(
        @Arg('input', () => UpdatemjBizAppsTasksTaskNotificationLogInput) input: UpdatemjBizAppsTasksTaskNotificationLogInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Notification Logs', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskNotificationLog_)
    async DeletemjBizAppsTasksTaskNotificationLog(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Notification Logs', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Risk Assessments
//****************************************************************************
@ObjectType({ description: "AI-generated project risk assessments and completion date forecasts linked to a root project Task, syncing latest health, confidence, and forecast completion date onto the Task." })
export class mjBizAppsTasksTaskRiskAssessment_ {
    @Field({description: "Primary key for the task risk assessment."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The project root task (or tracked task) evaluated by this risk assessment."}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true, description: "Timestamp when this risk assessment was produced."}) 
    AssessedAt?: Date;
        
    @Field({nullable: true, description: "Forecasted completion timestamp estimated by the Project Risk Analyst."}) 
    ForecastCompletionDate?: Date;
        
    @Field(() => Int, {nullable: true, description: "Confidence score (0-100) in the forecasted completion date and health status, synced onto Task.ConfidenceScore."}) 
    ForecastConfidence?: number;
        
    @Field({nullable: true, description: "Assessed project health status: OnTrack, AtRisk, OffTrack, Completed, or Paused."}) 
    @MaxLength(20)
    HealthStatus?: string;
        
    @Field(() => Float, {nullable: true, description: "ML model breach probability (0.0000 - 1.0000) consumed as one input to the risk assessment."}) 
    MLBreachProbability?: number;
        
    @Field({nullable: true, description: "JSON array of structured risk items ({ kind, severity, evidenceLinks, suggestedMitigation })."}) 
    Risks?: string;
        
    @Field({nullable: true, description: "Optional MemberJunction AI Agent Run that generated this assessment."}) 
    @MaxLength(36)
    AgentRunID?: string;
        
    @Field(() => Int, {nullable: true, description: "Input prompt token count consumed while generating this risk assessment."}) 
    PromptTokens?: number;
        
    @Field(() => Int, {nullable: true, description: "Output completion token count generated for this risk assessment."}) 
    CompletionTokens?: number;
        
    @Field(() => Float, {nullable: true, description: "Total LLM inference cost in USD attributed to this risk assessment."}) 
    TotalCostUSD?: number;
        
    @Field({description: "Record creation timestamp in UTC."}) 
    _mj__CreatedAt: Date;
        
    @Field({description: "Record last-updated timestamp in UTC."}) 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    AgentRun?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Risk Assessments
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskRiskAssessmentInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AssessedAt?: Date;

    @Field({ nullable: true })
    ForecastCompletionDate: Date | null;

    @Field(() => Int, { nullable: true })
    ForecastConfidence: number | null;

    @Field({ nullable: true })
    HealthStatus?: string;

    @Field(() => Float, { nullable: true })
    MLBreachProbability: number | null;

    @Field({ nullable: true })
    Risks?: string;

    @Field({ nullable: true })
    AgentRunID: string | null;

    @Field(() => Int, { nullable: true })
    PromptTokens: number | null;

    @Field(() => Int, { nullable: true })
    CompletionTokens: number | null;

    @Field(() => Float, { nullable: true })
    TotalCostUSD: number | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Risk Assessments
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskRiskAssessmentInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    AssessedAt?: Date;

    @Field({ nullable: true })
    ForecastCompletionDate?: Date | null;

    @Field(() => Int, { nullable: true })
    ForecastConfidence?: number | null;

    @Field({ nullable: true })
    HealthStatus?: string;

    @Field(() => Float, { nullable: true })
    MLBreachProbability?: number | null;

    @Field({ nullable: true })
    Risks?: string;

    @Field({ nullable: true })
    AgentRunID?: string | null;

    @Field(() => Int, { nullable: true })
    PromptTokens?: number | null;

    @Field(() => Int, { nullable: true })
    CompletionTokens?: number | null;

    @Field(() => Float, { nullable: true })
    TotalCostUSD?: number | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Risk Assessments
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskRiskAssessmentViewResult {
    @Field(() => [mjBizAppsTasksTaskRiskAssessment_])
    Results: mjBizAppsTasksTaskRiskAssessment_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskRiskAssessment_)
export class mjBizAppsTasksTaskRiskAssessmentResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskRiskAssessmentViewResult)
    async RunmjBizAppsTasksTaskRiskAssessmentViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskRiskAssessmentViewResult)
    async RunmjBizAppsTasksTaskRiskAssessmentViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskRiskAssessmentViewResult)
    async RunmjBizAppsTasksTaskRiskAssessmentDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Risk Assessments';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskRiskAssessment_, { nullable: true })
    async mjBizAppsTasksTaskRiskAssessment(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskRiskAssessment_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Risk Assessments', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskRiskAssessments')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Risk Assessments', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Risk Assessments', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskRiskAssessment_)
    async CreatemjBizAppsTasksTaskRiskAssessment(
        @Arg('input', () => CreatemjBizAppsTasksTaskRiskAssessmentInput) input: CreatemjBizAppsTasksTaskRiskAssessmentInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Risk Assessments', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskRiskAssessment_)
    async UpdatemjBizAppsTasksTaskRiskAssessment(
        @Arg('input', () => UpdatemjBizAppsTasksTaskRiskAssessmentInput) input: UpdatemjBizAppsTasksTaskRiskAssessmentInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Risk Assessments', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskRiskAssessment_)
    async DeletemjBizAppsTasksTaskRiskAssessment(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Risk Assessments', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Roles
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskRole_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field(() => Int, {nullable: true}) 
    Sequence?: number;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Roles
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskRoleInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Roles
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskRoleInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Roles
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskRoleViewResult {
    @Field(() => [mjBizAppsTasksTaskRole_])
    Results: mjBizAppsTasksTaskRole_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskRole_)
export class mjBizAppsTasksTaskRoleResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskRoleViewResult)
    async RunmjBizAppsTasksTaskRoleViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskRoleViewResult)
    async RunmjBizAppsTasksTaskRoleViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskRoleViewResult)
    async RunmjBizAppsTasksTaskRoleDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Roles';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskRole_, { nullable: true })
    async mjBizAppsTasksTaskRole(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskRole_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Roles', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskRoles')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Roles', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Roles', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskRole_)
    async CreatemjBizAppsTasksTaskRole(
        @Arg('input', () => CreatemjBizAppsTasksTaskRoleInput) input: CreatemjBizAppsTasksTaskRoleInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Roles', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskRole_)
    async UpdatemjBizAppsTasksTaskRole(
        @Arg('input', () => UpdatemjBizAppsTasksTaskRoleInput) input: UpdatemjBizAppsTasksTaskRoleInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Roles', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskRole_)
    async DeletemjBizAppsTasksTaskRole(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Roles', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Tag Links
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskTagLink_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TagID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Tag?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Tag Links
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTagLinkInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    TagID?: string;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Tag Links
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTagLinkInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    TagID?: string;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Tag Links
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTagLinkViewResult {
    @Field(() => [mjBizAppsTasksTaskTagLink_])
    Results: mjBizAppsTasksTaskTagLink_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTagLink_)
export class mjBizAppsTasksTaskTagLinkResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTagLinkViewResult)
    async RunmjBizAppsTasksTaskTagLinkViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTagLinkViewResult)
    async RunmjBizAppsTasksTaskTagLinkViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTagLinkViewResult)
    async RunmjBizAppsTasksTaskTagLinkDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Tag Links';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTagLink_, { nullable: true })
    async mjBizAppsTasksTaskTagLink(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTagLink_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Tag Links', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTagLinks')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Tag Links', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Tag Links', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTagLink_)
    async CreatemjBizAppsTasksTaskTagLink(
        @Arg('input', () => CreatemjBizAppsTasksTaskTagLinkInput) input: CreatemjBizAppsTasksTaskTagLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Tag Links', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTagLink_)
    async UpdatemjBizAppsTasksTaskTagLink(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTagLinkInput) input: UpdatemjBizAppsTasksTaskTagLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Tag Links', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTagLink_)
    async DeletemjBizAppsTasksTaskTagLink(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Tag Links', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Tags
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskTag_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true}) 
    @MaxLength(20)
    ColorCode?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Tags
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTagInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    ColorCode: string | null;

    @Field({ nullable: true })
    Description: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Tags
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTagInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    ColorCode?: string | null;

    @Field({ nullable: true })
    Description?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Tags
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTagViewResult {
    @Field(() => [mjBizAppsTasksTaskTag_])
    Results: mjBizAppsTasksTaskTag_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTag_)
export class mjBizAppsTasksTaskTagResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTagViewResult)
    async RunmjBizAppsTasksTaskTagViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTagViewResult)
    async RunmjBizAppsTasksTaskTagViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTagViewResult)
    async RunmjBizAppsTasksTaskTagDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Tags';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTag_, { nullable: true })
    async mjBizAppsTasksTaskTag(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTag_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Tags', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTags')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Tags', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Tags', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTag_)
    async CreatemjBizAppsTasksTaskTag(
        @Arg('input', () => CreatemjBizAppsTasksTaskTagInput) input: CreatemjBizAppsTasksTaskTagInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Tags', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTag_)
    async UpdatemjBizAppsTasksTaskTag(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTagInput) input: UpdatemjBizAppsTasksTaskTagInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Tags', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTag_)
    async DeletemjBizAppsTasksTaskTag(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Tags', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Template Item Dependencies
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskTemplateItemDependency_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    ItemID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    DependsOnItemID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(50)
    DependencyType?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Item?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    DependsOnItem?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Template Item Dependencies
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTemplateItemDependencyInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    ItemID?: string;

    @Field({ nullable: true })
    DependsOnItemID?: string;

    @Field({ nullable: true })
    DependencyType?: string;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Template Item Dependencies
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTemplateItemDependencyInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    ItemID?: string;

    @Field({ nullable: true })
    DependsOnItemID?: string;

    @Field({ nullable: true })
    DependencyType?: string;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Template Item Dependencies
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTemplateItemDependencyViewResult {
    @Field(() => [mjBizAppsTasksTaskTemplateItemDependency_])
    Results: mjBizAppsTasksTaskTemplateItemDependency_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTemplateItemDependency_)
export class mjBizAppsTasksTaskTemplateItemDependencyResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTemplateItemDependencyViewResult)
    async RunmjBizAppsTasksTaskTemplateItemDependencyViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateItemDependencyViewResult)
    async RunmjBizAppsTasksTaskTemplateItemDependencyViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateItemDependencyViewResult)
    async RunmjBizAppsTasksTaskTemplateItemDependencyDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Template Item Dependencies';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTemplateItemDependency_, { nullable: true })
    async mjBizAppsTasksTaskTemplateItemDependency(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTemplateItemDependency_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Template Item Dependencies', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTemplateItemDependencies')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Template Item Dependencies', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Template Item Dependencies', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplateItemDependency_)
    async CreatemjBizAppsTasksTaskTemplateItemDependency(
        @Arg('input', () => CreatemjBizAppsTasksTaskTemplateItemDependencyInput) input: CreatemjBizAppsTasksTaskTemplateItemDependencyInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Template Item Dependencies', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTemplateItemDependency_)
    async UpdatemjBizAppsTasksTaskTemplateItemDependency(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTemplateItemDependencyInput) input: UpdatemjBizAppsTasksTaskTemplateItemDependencyInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Template Item Dependencies', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplateItemDependency_)
    async DeletemjBizAppsTasksTaskTemplateItemDependency(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Template Item Dependencies', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Template Item Roles
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskTemplateItemRole_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    ItemID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    RoleID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Item?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Role?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Template Item Roles
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTemplateItemRoleInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    ItemID?: string;

    @Field({ nullable: true })
    RoleID?: string;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Template Item Roles
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTemplateItemRoleInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    ItemID?: string;

    @Field({ nullable: true })
    RoleID?: string;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Template Item Roles
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTemplateItemRoleViewResult {
    @Field(() => [mjBizAppsTasksTaskTemplateItemRole_])
    Results: mjBizAppsTasksTaskTemplateItemRole_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTemplateItemRole_)
export class mjBizAppsTasksTaskTemplateItemRoleResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTemplateItemRoleViewResult)
    async RunmjBizAppsTasksTaskTemplateItemRoleViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateItemRoleViewResult)
    async RunmjBizAppsTasksTaskTemplateItemRoleViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateItemRoleViewResult)
    async RunmjBizAppsTasksTaskTemplateItemRoleDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Template Item Roles';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTemplateItemRole_, { nullable: true })
    async mjBizAppsTasksTaskTemplateItemRole(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTemplateItemRole_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Template Item Roles', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTemplateItemRoles')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Template Item Roles', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Template Item Roles', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplateItemRole_)
    async CreatemjBizAppsTasksTaskTemplateItemRole(
        @Arg('input', () => CreatemjBizAppsTasksTaskTemplateItemRoleInput) input: CreatemjBizAppsTasksTaskTemplateItemRoleInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Template Item Roles', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTemplateItemRole_)
    async UpdatemjBizAppsTasksTaskTemplateItemRole(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTemplateItemRoleInput) input: UpdatemjBizAppsTasksTaskTemplateItemRoleInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Template Item Roles', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplateItemRole_)
    async DeletemjBizAppsTasksTaskTemplateItemRole(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Template Item Roles', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Template Items
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskTemplateItem_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TemplateID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Name?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    ParentItemID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(20)
    Priority?: string;
        
    @Field(() => Int, {nullable: true}) 
    DaysFromStart?: number;
        
    @Field(() => Float, {nullable: true}) 
    HoursEstimated?: number;
        
    @Field(() => Int, {nullable: true}) 
    Sequence?: number;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Template?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    ParentItem?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    RootParentItemID?: string;
        
    @Field(() => Int, {nullable: true}) 
    ParentItemIDDepth?: number;
        
    @Field({nullable: true}) 
    ParentItemIDPath?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    ParentItemIDIsLeaf?: boolean;
        
    @Field(() => Int, {nullable: true}) 
    ParentItemIDChildCount?: number;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Template Items
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTemplateItemInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TemplateID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    ParentItemID: string | null;

    @Field({ nullable: true })
    Priority?: string;

    @Field(() => Int, { nullable: true })
    DaysFromStart: number | null;

    @Field(() => Float, { nullable: true })
    HoursEstimated: number | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Template Items
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTemplateItemInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TemplateID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    ParentItemID?: string | null;

    @Field({ nullable: true })
    Priority?: string;

    @Field(() => Int, { nullable: true })
    DaysFromStart?: number | null;

    @Field(() => Float, { nullable: true })
    HoursEstimated?: number | null;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Template Items
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTemplateItemViewResult {
    @Field(() => [mjBizAppsTasksTaskTemplateItem_])
    Results: mjBizAppsTasksTaskTemplateItem_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTemplateItem_)
export class mjBizAppsTasksTaskTemplateItemResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTemplateItemViewResult)
    async RunmjBizAppsTasksTaskTemplateItemViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateItemViewResult)
    async RunmjBizAppsTasksTaskTemplateItemViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateItemViewResult)
    async RunmjBizAppsTasksTaskTemplateItemDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Template Items';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTemplateItem_, { nullable: true })
    async mjBizAppsTasksTaskTemplateItem(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTemplateItem_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Template Items', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTemplateItems')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Template Items', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Template Items', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplateItem_)
    async CreatemjBizAppsTasksTaskTemplateItem(
        @Arg('input', () => CreatemjBizAppsTasksTaskTemplateItemInput) input: CreatemjBizAppsTasksTaskTemplateItemInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Template Items', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTemplateItem_)
    async UpdatemjBizAppsTasksTaskTemplateItem(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTemplateItemInput) input: UpdatemjBizAppsTasksTaskTemplateItemInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Template Items', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplateItem_)
    async DeletemjBizAppsTasksTaskTemplateItem(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Template Items', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Templates
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskTemplate_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Name?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    CategoryID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TypeID?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    IsActive?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true, description: "Optional default Organization for tasks instantiated from this template. NULL indicates a global reusable playbook whose target Organization can be supplied at launch time."}) 
    @MaxLength(36)
    OrganizationID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Category?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Type?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Organization?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Templates
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTemplateInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    CategoryID: string | null;

    @Field({ nullable: true })
    TypeID: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    OrganizationID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Templates
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTemplateInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    CategoryID?: string | null;

    @Field({ nullable: true })
    TypeID?: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    OrganizationID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Templates
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTemplateViewResult {
    @Field(() => [mjBizAppsTasksTaskTemplate_])
    Results: mjBizAppsTasksTaskTemplate_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTemplate_)
export class mjBizAppsTasksTaskTemplateResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTemplateViewResult)
    async RunmjBizAppsTasksTaskTemplateViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateViewResult)
    async RunmjBizAppsTasksTaskTemplateViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTemplateViewResult)
    async RunmjBizAppsTasksTaskTemplateDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Templates';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTemplate_, { nullable: true })
    async mjBizAppsTasksTaskTemplate(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTemplate_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Templates', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTemplates')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Templates', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Templates', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplate_)
    async CreatemjBizAppsTasksTaskTemplate(
        @Arg('input', () => CreatemjBizAppsTasksTaskTemplateInput) input: CreatemjBizAppsTasksTaskTemplateInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Templates', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTemplate_)
    async UpdatemjBizAppsTasksTaskTemplate(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTemplateInput) input: UpdatemjBizAppsTasksTaskTemplateInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Templates', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTemplate_)
    async DeletemjBizAppsTasksTaskTemplate(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Templates', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Time Entries
//****************************************************************************
@ObjectType({ description: "Individual time entries logged by a person against a task on a specific business calendar date." })
export class mjBizAppsTasksTaskTimeEntry_ {
    @Field({description: "Primary key for the task time entry."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The task this time entry is logged against."}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true, description: "The Person who performed the work."}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true, description: "Business calendar date the work was performed on."}) 
    WorkDate?: Date;
        
    @Field(() => Int, {nullable: true, description: "Duration of work in whole minutes (1 to 1440)."}) 
    Minutes?: number;
        
    @Field({nullable: true, description: "Optional timestamp when the work interval started (populated for timer-backed entries)."}) 
    StartedAt?: Date;
        
    @Field({nullable: true, description: "Optional timestamp when the work interval ended (populated for timer-backed entries)."}) 
    EndedAt?: Date;
        
    @Field({nullable: true, description: "Narrative description of what was accomplished during this time entry."}) 
    Notes?: string;
        
    @Field({nullable: true, description: "How the time entry was created: Manual, Timer, Imported, or Agent."}) 
    @MaxLength(20)
    Source?: string;
        
    @Field(() => Boolean, {nullable: true, description: "Whether this time entry is billable to a client or external party."}) 
    IsBillable?: boolean;
        
    @Field({nullable: true, description: "Optional Timesheet this time entry has been attached to."}) 
    @MaxLength(36)
    TimesheetID?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Time Entries
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTimeEntryInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    WorkDate?: Date;

    @Field(() => Int, { nullable: true })
    Minutes?: number;

    @Field({ nullable: true })
    StartedAt: Date | null;

    @Field({ nullable: true })
    EndedAt: Date | null;

    @Field({ nullable: true })
    Notes: string | null;

    @Field({ nullable: true })
    Source?: string;

    @Field(() => Boolean, { nullable: true })
    IsBillable?: boolean;

    @Field({ nullable: true })
    TimesheetID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Time Entries
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTimeEntryInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    WorkDate?: Date;

    @Field(() => Int, { nullable: true })
    Minutes?: number;

    @Field({ nullable: true })
    StartedAt?: Date | null;

    @Field({ nullable: true })
    EndedAt?: Date | null;

    @Field({ nullable: true })
    Notes?: string | null;

    @Field({ nullable: true })
    Source?: string;

    @Field(() => Boolean, { nullable: true })
    IsBillable?: boolean;

    @Field({ nullable: true })
    TimesheetID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Time Entries
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTimeEntryViewResult {
    @Field(() => [mjBizAppsTasksTaskTimeEntry_])
    Results: mjBizAppsTasksTaskTimeEntry_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTimeEntry_)
export class mjBizAppsTasksTaskTimeEntryResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTimeEntryViewResult)
    async RunmjBizAppsTasksTaskTimeEntryViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTimeEntryViewResult)
    async RunmjBizAppsTasksTaskTimeEntryViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTimeEntryViewResult)
    async RunmjBizAppsTasksTaskTimeEntryDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Time Entries';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTimeEntry_, { nullable: true })
    async mjBizAppsTasksTaskTimeEntry(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTimeEntry_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Time Entries', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTimeEntries')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Time Entries', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Time Entries', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTimeEntry_)
    async CreatemjBizAppsTasksTaskTimeEntry(
        @Arg('input', () => CreatemjBizAppsTasksTaskTimeEntryInput) input: CreatemjBizAppsTasksTaskTimeEntryInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Time Entries', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTimeEntry_)
    async UpdatemjBizAppsTasksTaskTimeEntry(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTimeEntryInput) input: UpdatemjBizAppsTasksTaskTimeEntryInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Time Entries', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTimeEntry_)
    async DeletemjBizAppsTasksTaskTimeEntry(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Time Entries', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Time Entry Links
//****************************************************************************
@ObjectType({ description: "Polymorphic links from a TaskTimeEntry to external records such as invoice lines, journal entry lines, commits, or pull requests." })
export class mjBizAppsTasksTaskTimeEntryLink_ {
    @Field({description: "Primary key for the task time entry link."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The TaskTimeEntry being linked."}) 
    @MaxLength(36)
    TaskTimeEntryID?: string;
        
    @Field({nullable: true, description: "Target MemberJunction Entity ID for the linked external record."}) 
    @MaxLength(36)
    EntityID?: string;
        
    @Field({nullable: true, description: "Primary key value of the linked record in EntityID."}) 
    @MaxLength(450)
    RecordID?: string;
        
    @Field({nullable: true, description: "Semantic relationship of the linked record to the time entry: InvoiceLine, JournalEntryLine, Commit, PullRequest, or Related."}) 
    @MaxLength(30)
    Relationship?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Entity?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Time Entry Links
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTimeEntryLinkInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskTimeEntryID?: string;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Relationship?: string;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Time Entry Links
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTimeEntryLinkInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskTimeEntryID?: string;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Relationship?: string;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Time Entry Links
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTimeEntryLinkViewResult {
    @Field(() => [mjBizAppsTasksTaskTimeEntryLink_])
    Results: mjBizAppsTasksTaskTimeEntryLink_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTimeEntryLink_)
export class mjBizAppsTasksTaskTimeEntryLinkResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTimeEntryLinkViewResult)
    async RunmjBizAppsTasksTaskTimeEntryLinkViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTimeEntryLinkViewResult)
    async RunmjBizAppsTasksTaskTimeEntryLinkViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTimeEntryLinkViewResult)
    async RunmjBizAppsTasksTaskTimeEntryLinkDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Time Entry Links';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTimeEntryLink_, { nullable: true })
    async mjBizAppsTasksTaskTimeEntryLink(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTimeEntryLink_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Time Entry Links', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTimeEntryLinks')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Time Entry Links', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Time Entry Links', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTimeEntryLink_)
    async CreatemjBizAppsTasksTaskTimeEntryLink(
        @Arg('input', () => CreatemjBizAppsTasksTaskTimeEntryLinkInput) input: CreatemjBizAppsTasksTaskTimeEntryLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Time Entry Links', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTimeEntryLink_)
    async UpdatemjBizAppsTasksTaskTimeEntryLink(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTimeEntryLinkInput) input: UpdatemjBizAppsTasksTaskTimeEntryLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Time Entry Links', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTimeEntryLink_)
    async DeletemjBizAppsTasksTaskTimeEntryLink(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Time Entry Links', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Timers
//****************************************************************************
@ObjectType({ description: "Currently running task stopwatch per person. At most one row per PersonID exists at any time; stopping a timer deletes the row and writes TaskTimeEntry rows." })
export class mjBizAppsTasksTaskTimer_ {
    @Field({description: "Primary key for the running timer."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The task currently being timed."}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true, description: "The Person whose stopwatch is running (unique across TaskTimer)."}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true, description: "Timestamp when the timer was started."}) 
    StartedAt?: Date;
        
    @Field({nullable: true, description: "Draft work notes carried over into the resulting TaskTimeEntry rows when the timer stops."}) 
    Notes?: string;
        
    @Field(() => Boolean, {nullable: true, description: "Billable flag carried over into the resulting TaskTimeEntry rows when the timer stops."}) 
    IsBillable?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Timers
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTimerInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    StartedAt?: Date;

    @Field({ nullable: true })
    Notes: string | null;

    @Field(() => Boolean, { nullable: true })
    IsBillable?: boolean;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Timers
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTimerInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskID?: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    StartedAt?: Date;

    @Field({ nullable: true })
    Notes?: string | null;

    @Field(() => Boolean, { nullable: true })
    IsBillable?: boolean;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Timers
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTimerViewResult {
    @Field(() => [mjBizAppsTasksTaskTimer_])
    Results: mjBizAppsTasksTaskTimer_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTimer_)
export class mjBizAppsTasksTaskTimerResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTimerViewResult)
    async RunmjBizAppsTasksTaskTimerViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTimerViewResult)
    async RunmjBizAppsTasksTaskTimerViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTimerViewResult)
    async RunmjBizAppsTasksTaskTimerDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Timers';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTimer_, { nullable: true })
    async mjBizAppsTasksTaskTimer(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTimer_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Timers', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTimers')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Timers', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Timers', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTimer_)
    async CreatemjBizAppsTasksTaskTimer(
        @Arg('input', () => CreatemjBizAppsTasksTaskTimerInput) input: CreatemjBizAppsTasksTaskTimerInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Timers', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTimer_)
    async UpdatemjBizAppsTasksTaskTimer(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTimerInput) input: UpdatemjBizAppsTasksTaskTimerInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Timers', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTimer_)
    async DeletemjBizAppsTasksTaskTimer(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Timers', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Type Status
//****************************************************************************
@ObjectType({ description: "Dynamic domain statuses and lifecycle stages configured per Task Type." })
export class mjBizAppsTasksTaskTypeStatus_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The Task Type this status belongs to."}) 
    @MaxLength(36)
    TaskTypeID?: string;
        
    @Field({nullable: true, description: "Display name of the status (e.g. Legal Review, Redlining, Pending Signature)."}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true, description: "Stable machine code for this status within its Task Type (e.g. LEGAL_REVIEW, REDLINING)."}) 
    @MaxLength(50)
    Code?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field({nullable: true, description: "The standard macro-lifecycle state this domain status maps to (Open, InProgress, Blocked, Completed, Cancelled). Ensures progress rollup and Gantt calculations remain consistent."}) 
    @MaxLength(20)
    MacroStatus?: string;
        
    @Field(() => Int, {nullable: true, description: "Ordering sequence for pickers, stage progression bars, and Kanban columns."}) 
    Sequence?: number;
        
    @Field(() => Boolean, {nullable: true, description: "Whether this is the initial default status when a task of this type is created."}) 
    IsDefault?: boolean;
        
    @Field(() => Boolean, {nullable: true, description: "Whether this status represents a closed terminal state for the task."}) 
    IsTerminal?: boolean;
        
    @Field({nullable: true}) 
    @MaxLength(50)
    Color?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    IconClass?: string;
        
    @Field({nullable: true, description: "Action invoked when a task enters this specific status."}) 
    @MaxLength(36)
    OnEnterActionID?: string;
        
    @Field({nullable: true, description: "Action invoked when a task leaves this specific status."}) 
    @MaxLength(36)
    OnExitActionID?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    IsActive?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    TaskType?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnEnterAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnExitAction?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Type Status
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTypeStatusInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TaskTypeID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    MacroStatus?: string;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => Boolean, { nullable: true })
    IsDefault?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsTerminal?: boolean;

    @Field({ nullable: true })
    Color: string | null;

    @Field({ nullable: true })
    IconClass: string | null;

    @Field({ nullable: true })
    OnEnterActionID: string | null;

    @Field({ nullable: true })
    OnExitActionID: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Type Status
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTypeStatusInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TaskTypeID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    MacroStatus?: string;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => Boolean, { nullable: true })
    IsDefault?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsTerminal?: boolean;

    @Field({ nullable: true })
    Color?: string | null;

    @Field({ nullable: true })
    IconClass?: string | null;

    @Field({ nullable: true })
    OnEnterActionID?: string | null;

    @Field({ nullable: true })
    OnExitActionID?: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Type Status
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTypeStatusViewResult {
    @Field(() => [mjBizAppsTasksTaskTypeStatus_])
    Results: mjBizAppsTasksTaskTypeStatus_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskTypeStatus_)
export class mjBizAppsTasksTaskTypeStatusResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTypeStatusViewResult)
    async RunmjBizAppsTasksTaskTypeStatusViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTypeStatusViewResult)
    async RunmjBizAppsTasksTaskTypeStatusViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTypeStatusViewResult)
    async RunmjBizAppsTasksTaskTypeStatusDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Type Status';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskTypeStatus_, { nullable: true })
    async mjBizAppsTasksTaskTypeStatus(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskTypeStatus_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Type Status', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTypeStatus')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Type Status', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Type Status', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskTypeStatus_)
    async CreatemjBizAppsTasksTaskTypeStatus(
        @Arg('input', () => CreatemjBizAppsTasksTaskTypeStatusInput) input: CreatemjBizAppsTasksTaskTypeStatusInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Type Status', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskTypeStatus_)
    async UpdatemjBizAppsTasksTaskTypeStatus(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTypeStatusInput) input: UpdatemjBizAppsTasksTaskTypeStatusInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Type Status', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskTypeStatus_)
    async DeletemjBizAppsTasksTaskTypeStatus(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Type Status', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Task Types
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTaskType_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    IconClass?: string;
        
    @Field({nullable: true}) 
    @MaxLength(20)
    DefaultPriority?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    OnAssignActionID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    OnCompleteActionID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    OnOverdueActionID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    OnPercentChangeActionID?: string;
        
    @Field(() => Boolean, {nullable: true}) 
    IsActive?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true, description: "Action invoked when a task of this type transitions to a rejected decision (post-commit, non-blocking). Used by approval workflows."}) 
    @MaxLength(36)
    OnRejectActionID?: string;
        
    @Field({nullable: true, description: "Action invoked when a task of this type transitions to Cancelled (post-commit, non-blocking)."}) 
    @MaxLength(36)
    OnCancelActionID?: string;
        
    @Field({nullable: true, description: "Stable unique machine code for programmatic lookups and cross-app metadata references."}) 
    @MaxLength(50)
    Code?: string;
        
    @Field({nullable: true, description: "Action invoked when a task of this type is first created (e.g. kicks off a task graph workflow, initialization agent, or subtask template generator)."}) 
    @MaxLength(36)
    OnCreateActionID?: string;
        
    @Field({nullable: true, description: "Action invoked whenever a task of this type changes status."}) 
    @MaxLength(36)
    OnStatusChangeActionID?: string;
        
    @Field(() => Boolean, {nullable: true, description: "When true, tasks of this type are approvals: they appear in the approvals inbox of each assignee, who records a decision on them."}) 
    IsApproval?: boolean;
        
    @Field({nullable: true, description: "Optional MemberJunction Entity name (e.g. MJ_BizApps_Tasks_GitHub: Git Hub Issue Tasks, MJ_BizApps_Planning: Priority Tasks) of the disjoint IS-A child of MJ_BizApps_Tasks: Tasks provisioned for tasks of this type. Read declaratively by Task SubtypeSelector (TypeID.ExtensionEntity)."}) 
    @MaxLength(255)
    ExtensionEntity?: string;
        
    @Field(() => Boolean, {nullable: true, description: "When true on an approval task type, only an assigned approver (and never the task creator unless exempt) may record a decision on tasks of this type, regardless of the global PreventSelfApproval setting."}) 
    RequiresAssigneeDecision?: boolean;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnAssignAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnCompleteAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnOverdueAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnPercentChangeAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnRejectAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnCancelAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnCreateAction?: string;
        
    @Field({nullable: true}) 
    @MaxLength(425)
    OnStatusChangeAction?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Types
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskTypeInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    IconClass: string | null;

    @Field({ nullable: true })
    DefaultPriority?: string;

    @Field({ nullable: true })
    OnAssignActionID: string | null;

    @Field({ nullable: true })
    OnCompleteActionID: string | null;

    @Field({ nullable: true })
    OnOverdueActionID: string | null;

    @Field({ nullable: true })
    OnPercentChangeActionID: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    OnRejectActionID: string | null;

    @Field({ nullable: true })
    OnCancelActionID: string | null;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    OnCreateActionID: string | null;

    @Field({ nullable: true })
    OnStatusChangeActionID: string | null;

    @Field(() => Boolean, { nullable: true })
    IsApproval?: boolean;

    @Field({ nullable: true })
    ExtensionEntity: string | null;

    @Field(() => Boolean, { nullable: true })
    RequiresAssigneeDecision?: boolean;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Task Types
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskTypeInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    IconClass?: string | null;

    @Field({ nullable: true })
    DefaultPriority?: string;

    @Field({ nullable: true })
    OnAssignActionID?: string | null;

    @Field({ nullable: true })
    OnCompleteActionID?: string | null;

    @Field({ nullable: true })
    OnOverdueActionID?: string | null;

    @Field({ nullable: true })
    OnPercentChangeActionID?: string | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    OnRejectActionID?: string | null;

    @Field({ nullable: true })
    OnCancelActionID?: string | null;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    OnCreateActionID?: string | null;

    @Field({ nullable: true })
    OnStatusChangeActionID?: string | null;

    @Field(() => Boolean, { nullable: true })
    IsApproval?: boolean;

    @Field({ nullable: true })
    ExtensionEntity?: string | null;

    @Field(() => Boolean, { nullable: true })
    RequiresAssigneeDecision?: boolean;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Task Types
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskTypeViewResult {
    @Field(() => [mjBizAppsTasksTaskType_])
    Results: mjBizAppsTasksTaskType_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTaskType_)
export class mjBizAppsTasksTaskTypeResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskTypeViewResult)
    async RunmjBizAppsTasksTaskTypeViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTypeViewResult)
    async RunmjBizAppsTasksTaskTypeViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskTypeViewResult)
    async RunmjBizAppsTasksTaskTypeDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Task Types';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTaskType_, { nullable: true })
    async mjBizAppsTasksTaskType(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTaskType_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Task Types', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTaskTypes')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Task Types', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Task Types', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTaskType_)
    async CreatemjBizAppsTasksTaskType(
        @Arg('input', () => CreatemjBizAppsTasksTaskTypeInput) input: CreatemjBizAppsTasksTaskTypeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Task Types', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTaskType_)
    async UpdatemjBizAppsTasksTaskType(
        @Arg('input', () => UpdatemjBizAppsTasksTaskTypeInput) input: UpdatemjBizAppsTasksTaskTypeInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Task Types', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTaskType_)
    async DeletemjBizAppsTasksTaskType(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Task Types', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Tasks
//****************************************************************************
@ObjectType()
export class mjBizAppsTasksTask_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Name?: string;
        
    @Field({nullable: true}) 
    Description?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    TypeID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    CategoryID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    ParentID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(50)
    Status?: string;
        
    @Field({nullable: true}) 
    @MaxLength(20)
    Priority?: string;
        
    @Field({nullable: true}) 
    StartedAt?: Date;
        
    @Field({nullable: true}) 
    DueAt?: Date;
        
    @Field({nullable: true}) 
    CompletedAt?: Date;
        
    @Field(() => Float, {nullable: true}) 
    HoursEstimated?: number;
        
    @Field(() => Float, {nullable: true}) 
    HoursActual?: number;
        
    @Field(() => Int, {nullable: true}) 
    PercentComplete?: number;
        
    @Field(() => Int, {nullable: true}) 
    Sequence?: number;
        
    @Field({nullable: true}) 
    BlockedReason?: string;
        
    @Field({nullable: true}) 
    CompletionNotes?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    CreatedByPersonID?: string;
        
    @Field({nullable: true}) 
    OverdueNotifiedAt?: Date;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true, description: "Optional reference to the dynamic TaskTypeStatus definition for tasks with type-specific lifecycles."}) 
    @MaxLength(36)
    TaskTypeStatusID?: string;
        
    @Field(() => Float, {nullable: true, description: "Predicted probability (0.0000 - 1.0000) that this task breaches its target due date or SLA."}) 
    PredictedSLABreachProbability?: number;
        
    @Field({nullable: true, description: "Operational SLA breach risk tier: Low (<0.30), Medium (0.30-0.70), High (>0.70), or Critical."}) 
    @MaxLength(20)
    PredictedSLARiskBand?: string;
        
    @Field({nullable: true, description: "Timestamp when this task was last scored by the predictive SLA breach model."}) 
    PredictedSLAScoredAt?: Date;
        
    @Field({nullable: true, description: "Qualitative health status for measurable or tracked tasks: OnTrack, AtRisk, OffTrack, Completed, or Paused."}) 
    @MaxLength(20)
    HealthStatus?: string;
        
    @Field(() => Int, {nullable: true, description: "Owner confidence score (0-100) that this task will achieve its target or deliverable on time."}) 
    ConfidenceScore?: number;
        
    @Field(() => Float, {nullable: true, description: "Starting baseline value for a measurable task or quantitative deliverable."}) 
    BaselineValue?: number;
        
    @Field(() => Float, {nullable: true, description: "Target goal value for a measurable task or quantitative deliverable."}) 
    TargetValue?: number;
        
    @Field(() => Float, {nullable: true, description: "Latest actual measured value for a measurable task or deliverable, updated automatically by TaskCheckIn records."}) 
    CurrentValue?: number;
        
    @Field({nullable: true, description: "Unit of measure for BaselineValue, TargetValue, and CurrentValue on measurable tasks (e.g., %, USD, Hours, Days, Items, NPS)."}) 
    @MaxLength(50)
    UnitOfMeasure?: string;
        
    @Field({nullable: true, description: "Direction of improvement for quantitative task metrics: Increase, Decrease, or Maintain."}) 
    @MaxLength(20)
    MetricDirection?: string;
        
    @Field(() => Float, {nullable: true, description: "Relative weight (default 1.00) when rolling up child task progress, health, and confidence into a parent task."}) 
    RollupWeight?: number;
        
    @Field({nullable: true, description: "Tracking period or cycle identifier for scheduled or measurable tasks (e.g., 2026-Q4, FY2027, H1-2026)."}) 
    @MaxLength(50)
    PlanningPeriod?: string;
        
    @Field({nullable: true, description: "Expected progress check-in frequency for this task: Daily, Weekly, BiWeekly, Monthly, Quarterly, or None."}) 
    @MaxLength(20)
    CheckInCadence?: string;
        
    @Field({nullable: true, description: "Timestamp when the most recent Task Check In progress update was recorded for this task."}) 
    LastCheckInAt?: Date;
        
    @Field({nullable: true, description: "Timestamp when the next progress check-in is due based on CheckInCadence; used for scheduled check-in reminders."}) 
    NextCheckInDueAt?: Date;
        
    @Field({nullable: true, description: "Optional owning or scoping Organization for this task (supports both internal legal entities mirrored from MJ: Companies via Organization.LinkedCompanyID and external client/partner organizations). Child sub-tasks inherit their parent OrganizationID by default."}) 
    @MaxLength(36)
    OrganizationID?: string;
        
    @Field({nullable: true, description: "Controls who may read this task and its child records (assignments, dependencies, check-ins, comments, links, activities, time entries, risk assessments). Team (default) is visible to the creator, assignees, root-task owner, and everyone up their reporting chains; Private restricts visibility to the creator and assignees; Organization makes the task visible to everyone in the task's organization."}) 
    @MaxLength(20)
    Visibility?: string;
        
    @Field({nullable: true, description: "AI-forecasted completion date synced from the latest Task Risk Assessment for project health rollups and Chief of Staff briefings."}) 
    ForecastCompletionDate?: Date;
        
    @Field({nullable: true, description: "Template ID stamped on the root task of a recurring playbook run; combined with OrganizationID and RecurrencePeriodKey in UX_Task_RecurringPlaybook_Org_Period to guarantee atomic idempotency."}) 
    @MaxLength(36)
    RecurrenceTemplateID?: string;
        
    @Field({nullable: true, description: "Fiscal or recurrence period key (e.g., 2026-12 or 2026-Q4) stamped on the root task of a recurring playbook run for database-enforced uniqueness per organization and template."}) 
    @MaxLength(40)
    RecurrencePeriodKey?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    Type?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Category?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Parent?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    CreatedByPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    TaskTypeStatus?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Organization?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    RecurrenceTemplate?: string;
        
    @Field({nullable: true}) 
    @MaxLength(36)
    RootParentID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(8)
    IsSLABreached?: string;
        
    @Field(() => Int, {nullable: true}) 
    LeadDays?: number;
        
    @Field(() => Int, {nullable: true}) 
    AssignmentsCount?: number;
        
    @Field(() => Int, {nullable: true}) 
    CommentsCount?: number;
        
    @Field(() => Int, {nullable: true}) 
    LoggedMinutes?: number;
        
    @Field(() => Int, {nullable: true}) 
    AgentRunCount?: number;
        
    @Field(() => Float, {nullable: true}) 
    AgentCost?: number;
        
    @Field(() => Int, {nullable: true}) 
    AgentTokens?: number;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Tasks
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTaskInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    TypeID?: string;

    @Field({ nullable: true })
    CategoryID: string | null;

    @Field({ nullable: true })
    ParentID: string | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    Priority?: string;

    @Field({ nullable: true })
    StartedAt: Date | null;

    @Field({ nullable: true })
    DueAt: Date | null;

    @Field({ nullable: true })
    CompletedAt: Date | null;

    @Field(() => Float, { nullable: true })
    HoursEstimated: number | null;

    @Field(() => Float, { nullable: true })
    HoursActual: number | null;

    @Field(() => Int, { nullable: true })
    PercentComplete?: number;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field({ nullable: true })
    BlockedReason: string | null;

    @Field({ nullable: true })
    CompletionNotes: string | null;

    @Field({ nullable: true })
    CreatedByPersonID: string | null;

    @Field({ nullable: true })
    OverdueNotifiedAt: Date | null;

    @Field({ nullable: true })
    TaskTypeStatusID: string | null;

    @Field(() => Float, { nullable: true })
    PredictedSLABreachProbability: number | null;

    @Field({ nullable: true })
    PredictedSLARiskBand: string | null;

    @Field({ nullable: true })
    PredictedSLAScoredAt: Date | null;

    @Field({ nullable: true })
    HealthStatus: string | null;

    @Field(() => Int, { nullable: true })
    ConfidenceScore: number | null;

    @Field(() => Float, { nullable: true })
    BaselineValue: number | null;

    @Field(() => Float, { nullable: true })
    TargetValue: number | null;

    @Field(() => Float, { nullable: true })
    CurrentValue: number | null;

    @Field({ nullable: true })
    UnitOfMeasure: string | null;

    @Field({ nullable: true })
    MetricDirection: string | null;

    @Field(() => Float, { nullable: true })
    RollupWeight?: number;

    @Field({ nullable: true })
    PlanningPeriod: string | null;

    @Field({ nullable: true })
    CheckInCadence: string | null;

    @Field({ nullable: true })
    LastCheckInAt: Date | null;

    @Field({ nullable: true })
    NextCheckInDueAt: Date | null;

    @Field({ nullable: true })
    OrganizationID: string | null;

    @Field({ nullable: true })
    Visibility?: string;

    @Field({ nullable: true })
    ForecastCompletionDate: Date | null;

    @Field({ nullable: true })
    RecurrenceTemplateID: string | null;

    @Field({ nullable: true })
    RecurrencePeriodKey: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Tasks
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTaskInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    TypeID?: string;

    @Field({ nullable: true })
    CategoryID?: string | null;

    @Field({ nullable: true })
    ParentID?: string | null;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    Priority?: string;

    @Field({ nullable: true })
    StartedAt?: Date | null;

    @Field({ nullable: true })
    DueAt?: Date | null;

    @Field({ nullable: true })
    CompletedAt?: Date | null;

    @Field(() => Float, { nullable: true })
    HoursEstimated?: number | null;

    @Field(() => Float, { nullable: true })
    HoursActual?: number | null;

    @Field(() => Int, { nullable: true })
    PercentComplete?: number;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field({ nullable: true })
    BlockedReason?: string | null;

    @Field({ nullable: true })
    CompletionNotes?: string | null;

    @Field({ nullable: true })
    CreatedByPersonID?: string | null;

    @Field({ nullable: true })
    OverdueNotifiedAt?: Date | null;

    @Field({ nullable: true })
    TaskTypeStatusID?: string | null;

    @Field(() => Float, { nullable: true })
    PredictedSLABreachProbability?: number | null;

    @Field({ nullable: true })
    PredictedSLARiskBand?: string | null;

    @Field({ nullable: true })
    PredictedSLAScoredAt?: Date | null;

    @Field({ nullable: true })
    HealthStatus?: string | null;

    @Field(() => Int, { nullable: true })
    ConfidenceScore?: number | null;

    @Field(() => Float, { nullable: true })
    BaselineValue?: number | null;

    @Field(() => Float, { nullable: true })
    TargetValue?: number | null;

    @Field(() => Float, { nullable: true })
    CurrentValue?: number | null;

    @Field({ nullable: true })
    UnitOfMeasure?: string | null;

    @Field({ nullable: true })
    MetricDirection?: string | null;

    @Field(() => Float, { nullable: true })
    RollupWeight?: number;

    @Field({ nullable: true })
    PlanningPeriod?: string | null;

    @Field({ nullable: true })
    CheckInCadence?: string | null;

    @Field({ nullable: true })
    LastCheckInAt?: Date | null;

    @Field({ nullable: true })
    NextCheckInDueAt?: Date | null;

    @Field({ nullable: true })
    OrganizationID?: string | null;

    @Field({ nullable: true })
    Visibility?: string;

    @Field({ nullable: true })
    ForecastCompletionDate?: Date | null;

    @Field({ nullable: true })
    RecurrenceTemplateID?: string | null;

    @Field({ nullable: true })
    RecurrencePeriodKey?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Tasks
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTaskViewResult {
    @Field(() => [mjBizAppsTasksTask_])
    Results: mjBizAppsTasksTask_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTask_)
export class mjBizAppsTasksTaskResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTaskViewResult)
    async RunmjBizAppsTasksTaskViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskViewResult)
    async RunmjBizAppsTasksTaskViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTaskViewResult)
    async RunmjBizAppsTasksTaskDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Tasks';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTask_, { nullable: true })
    async mjBizAppsTasksTask(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTask_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Tasks', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTasks')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Tasks', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Tasks', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTask_)
    async CreatemjBizAppsTasksTask(
        @Arg('input', () => CreatemjBizAppsTasksTaskInput) input: CreatemjBizAppsTasksTaskInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Tasks', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTask_)
    async UpdatemjBizAppsTasksTask(
        @Arg('input', () => UpdatemjBizAppsTasksTaskInput) input: UpdatemjBizAppsTasksTaskInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Tasks', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTask_)
    async DeletemjBizAppsTasksTask(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Tasks', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Time Approvers
//****************************************************************************
@ObjectType({ description: "Configurable directory of who approves whose time, optionally scoped to a specific worker, root project task, or external entity record." })
export class mjBizAppsTasksTimeApprover_ {
    @Field({description: "Primary key for the time approver rule."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The Person who is granted time approval authority by this rule."}) 
    @MaxLength(36)
    ApproverPersonID?: string;
        
    @Field({nullable: true, description: "Optional Worker Person whose time this rule applies to (NULL matches any worker)."}) 
    @MaxLength(36)
    WorkerPersonID?: string;
        
    @Field({nullable: true, description: "Optional project/parent Task this rule scopes approval to (NULL matches any task)."}) 
    @MaxLength(36)
    ScopeTaskID?: string;
        
    @Field(() => Boolean, {nullable: true, description: "When ScopeTaskID is set, whether sub-tasks beneath ScopeTaskID also match this rule."}) 
    IncludeDescendants?: boolean;
        
    @Field({nullable: true, description: "Optional MJ Entity ID when scoping approval to tasks linked to an external record via TaskLink."}) 
    @MaxLength(36)
    ScopeEntityID?: string;
        
    @Field({nullable: true, description: "Companion record ID in ScopeEntityID when scoping approval to tasks linked via TaskLink."}) 
    @MaxLength(450)
    ScopeRecordID?: string;
        
    @Field({nullable: true, description: "Optional start date from which this approver rule is effective."}) 
    EffectiveFrom?: Date;
        
    @Field({nullable: true, description: "Optional end date through which this approver rule is effective."}) 
    EffectiveTo?: Date;
        
    @Field(() => Boolean, {nullable: true, description: "Whether this approver rule is currently active."}) 
    IsActive?: boolean;
        
    @Field({nullable: true, description: "Optional administrative notes about this approver rule."}) 
    Notes?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    ApproverPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    WorkerPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    ScopeTask?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    ScopeEntity?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Time Approvers
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTimeApproverInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    ApproverPersonID?: string;

    @Field({ nullable: true })
    WorkerPersonID: string | null;

    @Field({ nullable: true })
    ScopeTaskID: string | null;

    @Field(() => Boolean, { nullable: true })
    IncludeDescendants?: boolean;

    @Field({ nullable: true })
    ScopeEntityID: string | null;

    @Field({ nullable: true })
    ScopeRecordID: string | null;

    @Field({ nullable: true })
    EffectiveFrom: Date | null;

    @Field({ nullable: true })
    EffectiveTo: Date | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    Notes: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Time Approvers
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTimeApproverInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    ApproverPersonID?: string;

    @Field({ nullable: true })
    WorkerPersonID?: string | null;

    @Field({ nullable: true })
    ScopeTaskID?: string | null;

    @Field(() => Boolean, { nullable: true })
    IncludeDescendants?: boolean;

    @Field({ nullable: true })
    ScopeEntityID?: string | null;

    @Field({ nullable: true })
    ScopeRecordID?: string | null;

    @Field({ nullable: true })
    EffectiveFrom?: Date | null;

    @Field({ nullable: true })
    EffectiveTo?: Date | null;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field({ nullable: true })
    Notes?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Time Approvers
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTimeApproverViewResult {
    @Field(() => [mjBizAppsTasksTimeApprover_])
    Results: mjBizAppsTasksTimeApprover_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTimeApprover_)
export class mjBizAppsTasksTimeApproverResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTimeApproverViewResult)
    async RunmjBizAppsTasksTimeApproverViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimeApproverViewResult)
    async RunmjBizAppsTasksTimeApproverViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimeApproverViewResult)
    async RunmjBizAppsTasksTimeApproverDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Time Approvers';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTimeApprover_, { nullable: true })
    async mjBizAppsTasksTimeApprover(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTimeApprover_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Time Approvers', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTimeApprovers')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Time Approvers', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Time Approvers', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTimeApprover_)
    async CreatemjBizAppsTasksTimeApprover(
        @Arg('input', () => CreatemjBizAppsTasksTimeApproverInput) input: CreatemjBizAppsTasksTimeApproverInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Time Approvers', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTimeApprover_)
    async UpdatemjBizAppsTasksTimeApprover(
        @Arg('input', () => UpdatemjBizAppsTasksTimeApproverInput) input: UpdatemjBizAppsTasksTimeApproverInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Time Approvers', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTimeApprover_)
    async DeletemjBizAppsTasksTimeApprover(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Time Approvers', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Timesheet Approvals
//****************************************************************************
@ObjectType({ description: "Per-project approval slice of a submitted timesheet, backed by a real approval Task in the Tasks inbox." })
export class mjBizAppsTasksTimesheetApproval_ {
    @Field({description: "Primary key for the timesheet approval part."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The Timesheet this approval slice belongs to."}) 
    @MaxLength(36)
    TimesheetID?: string;
        
    @Field(() => Int, {nullable: true, description: "Submission round number (1 on initial submit, incremented on each resubmit)."}) 
    SubmissionRound?: number;
        
    @Field({nullable: true, description: "Root project task for this approval slice, or NULL for the whole-timesheet / unassigned slice."}) 
    @MaxLength(36)
    ScopeTaskID?: string;
        
    @Field({nullable: true, description: "The approval Task created in the Tasks inbox for this slice."}) 
    @MaxLength(36)
    ApprovalTaskID?: string;
        
    @Field(() => Int, {nullable: true, description: "Total minutes in this approval slice at submission time."}) 
    Minutes?: number;
        
    @Field(() => Int, {nullable: true, description: "Total billable minutes in this approval slice at submission time."}) 
    BillableMinutes?: number;
        
    @Field(() => Int, {nullable: true, description: "Number of TaskTimeEntry rows included in this approval slice."}) 
    EntryCount?: number;
        
    @Field({nullable: true, description: "Deterministic SHA-256 hex digest of the slice time entries, used to carry forward unchanged Approved parts across resubmissions."}) 
    @MaxLength(64)
    SnapshotHash?: string;
        
    @Field({nullable: true, description: "Current status of this approval slice: Pending, Approved, Rejected, or Canceled."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "The Person who recorded the approval or rejection decision."}) 
    @MaxLength(36)
    DecidedByPersonID?: string;
        
    @Field({nullable: true, description: "Timestamp when the decision on this slice was recorded."}) 
    DecidedAt?: Date;
        
    @Field({nullable: true, description: "Notes or feedback provided by the approver when deciding this slice."}) 
    DecisionNotes?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    ScopeTask?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    ApprovalTask?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    DecidedByPerson?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheet Approvals
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTimesheetApprovalInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TimesheetID?: string;

    @Field(() => Int, { nullable: true })
    SubmissionRound?: number;

    @Field({ nullable: true })
    ScopeTaskID: string | null;

    @Field({ nullable: true })
    ApprovalTaskID?: string;

    @Field(() => Int, { nullable: true })
    Minutes?: number;

    @Field(() => Int, { nullable: true })
    BillableMinutes?: number;

    @Field(() => Int, { nullable: true })
    EntryCount?: number;

    @Field({ nullable: true })
    SnapshotHash?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    DecidedByPersonID: string | null;

    @Field({ nullable: true })
    DecidedAt: Date | null;

    @Field({ nullable: true })
    DecisionNotes: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheet Approvals
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTimesheetApprovalInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TimesheetID?: string;

    @Field(() => Int, { nullable: true })
    SubmissionRound?: number;

    @Field({ nullable: true })
    ScopeTaskID?: string | null;

    @Field({ nullable: true })
    ApprovalTaskID?: string;

    @Field(() => Int, { nullable: true })
    Minutes?: number;

    @Field(() => Int, { nullable: true })
    BillableMinutes?: number;

    @Field(() => Int, { nullable: true })
    EntryCount?: number;

    @Field({ nullable: true })
    SnapshotHash?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    DecidedByPersonID?: string | null;

    @Field({ nullable: true })
    DecidedAt?: Date | null;

    @Field({ nullable: true })
    DecisionNotes?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Timesheet Approvals
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTimesheetApprovalViewResult {
    @Field(() => [mjBizAppsTasksTimesheetApproval_])
    Results: mjBizAppsTasksTimesheetApproval_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTimesheetApproval_)
export class mjBizAppsTasksTimesheetApprovalResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTimesheetApprovalViewResult)
    async RunmjBizAppsTasksTimesheetApprovalViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetApprovalViewResult)
    async RunmjBizAppsTasksTimesheetApprovalViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetApprovalViewResult)
    async RunmjBizAppsTasksTimesheetApprovalDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Timesheet Approvals';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTimesheetApproval_, { nullable: true })
    async mjBizAppsTasksTimesheetApproval(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTimesheetApproval_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Timesheet Approvals', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTimesheetApprovals')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Timesheet Approvals', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Timesheet Approvals', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTimesheetApproval_)
    async CreatemjBizAppsTasksTimesheetApproval(
        @Arg('input', () => CreatemjBizAppsTasksTimesheetApprovalInput) input: CreatemjBizAppsTasksTimesheetApprovalInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Timesheet Approvals', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTimesheetApproval_)
    async UpdatemjBizAppsTasksTimesheetApproval(
        @Arg('input', () => UpdatemjBizAppsTasksTimesheetApprovalInput) input: UpdatemjBizAppsTasksTimesheetApprovalInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Timesheet Approvals', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTimesheetApproval_)
    async DeletemjBizAppsTasksTimesheetApproval(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Timesheet Approvals', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Timesheet Links
//****************************************************************************
@ObjectType({ description: "Polymorphic links from a Timesheet to external records such as payroll batches, invoices, or expense reports." })
export class mjBizAppsTasksTimesheetLink_ {
    @Field({description: "Primary key for the timesheet link."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The Timesheet being linked."}) 
    @MaxLength(36)
    TimesheetID?: string;
        
    @Field({nullable: true, description: "Target MemberJunction Entity ID for the linked external record."}) 
    @MaxLength(36)
    EntityID?: string;
        
    @Field({nullable: true, description: "Primary key value of the linked record in EntityID."}) 
    @MaxLength(450)
    RecordID?: string;
        
    @Field({nullable: true, description: "Semantic relationship of the linked record to the timesheet: PayrollBatch, Invoice, ExpenseReport, or Related."}) 
    @MaxLength(30)
    Relationship?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Entity?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheet Links
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTimesheetLinkInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    TimesheetID?: string;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Relationship?: string;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheet Links
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTimesheetLinkInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    TimesheetID?: string;

    @Field({ nullable: true })
    EntityID?: string;

    @Field({ nullable: true })
    RecordID?: string;

    @Field({ nullable: true })
    Relationship?: string;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Timesheet Links
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTimesheetLinkViewResult {
    @Field(() => [mjBizAppsTasksTimesheetLink_])
    Results: mjBizAppsTasksTimesheetLink_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTimesheetLink_)
export class mjBizAppsTasksTimesheetLinkResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTimesheetLinkViewResult)
    async RunmjBizAppsTasksTimesheetLinkViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetLinkViewResult)
    async RunmjBizAppsTasksTimesheetLinkViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetLinkViewResult)
    async RunmjBizAppsTasksTimesheetLinkDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Timesheet Links';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTimesheetLink_, { nullable: true })
    async mjBizAppsTasksTimesheetLink(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTimesheetLink_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Timesheet Links', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTimesheetLinks')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Timesheet Links', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Timesheet Links', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTimesheetLink_)
    async CreatemjBizAppsTasksTimesheetLink(
        @Arg('input', () => CreatemjBizAppsTasksTimesheetLinkInput) input: CreatemjBizAppsTasksTimesheetLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Timesheet Links', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTimesheetLink_)
    async UpdatemjBizAppsTasksTimesheetLink(
        @Arg('input', () => UpdatemjBizAppsTasksTimesheetLinkInput) input: UpdatemjBizAppsTasksTimesheetLinkInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Timesheet Links', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTimesheetLink_)
    async DeletemjBizAppsTasksTimesheetLink(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Timesheet Links', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Timesheet Schedules
//****************************************************************************
@ObjectType({ description: "Effective-dated timesheet period cadence schedule, globally or scoped to a specific Person or external entity record." })
export class mjBizAppsTasksTimesheetSchedule_ {
    @Field({description: "Primary key for the timesheet schedule."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "Optional Person this schedule applies to (NULL for organization/entity-scoped or global schedules)."}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true, description: "Optional MJ Entity ID when scoping the schedule to an organization or department record."}) 
    @MaxLength(36)
    ScopeEntityID?: string;
        
    @Field({nullable: true, description: "Companion record ID in ScopeEntityID for entity-scoped schedules."}) 
    @MaxLength(450)
    ScopeRecordID?: string;
        
    @Field({nullable: true, description: "Timesheet period cadence: Weekly, BiWeekly, SemiMonthly, or Monthly."}) 
    @MaxLength(20)
    Cadence?: string;
        
    @Field({nullable: true, description: "First day of the work week for Weekly and BiWeekly cadences: Monday, Sunday, or Saturday."}) 
    @MaxLength(10)
    WeekStartDay?: string;
        
    @Field({nullable: true, description: "Anchor date (which must fall on WeekStartDay) defining the 14-day boundary for BiWeekly cadences."}) 
    BiWeeklyAnchorDate?: Date;
        
    @Field({nullable: true, description: "Inclusive start date from which this schedule is effective (must fall on a period boundary)."}) 
    EffectiveFrom?: Date;
        
    @Field({nullable: true, description: "Optional inclusive end date through which this schedule is effective."}) 
    EffectiveTo?: Date;
        
    @Field({nullable: true, description: "Optional notes explaining this schedule or cadence change."}) 
    Notes?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    ScopeEntity?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheet Schedules
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTimesheetScheduleInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    PersonID: string | null;

    @Field({ nullable: true })
    ScopeEntityID: string | null;

    @Field({ nullable: true })
    ScopeRecordID: string | null;

    @Field({ nullable: true })
    Cadence?: string;

    @Field({ nullable: true })
    WeekStartDay?: string;

    @Field({ nullable: true })
    BiWeeklyAnchorDate?: Date;

    @Field({ nullable: true })
    EffectiveFrom?: Date;

    @Field({ nullable: true })
    EffectiveTo: Date | null;

    @Field({ nullable: true })
    Notes: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheet Schedules
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTimesheetScheduleInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    PersonID?: string | null;

    @Field({ nullable: true })
    ScopeEntityID?: string | null;

    @Field({ nullable: true })
    ScopeRecordID?: string | null;

    @Field({ nullable: true })
    Cadence?: string;

    @Field({ nullable: true })
    WeekStartDay?: string;

    @Field({ nullable: true })
    BiWeeklyAnchorDate?: Date;

    @Field({ nullable: true })
    EffectiveFrom?: Date;

    @Field({ nullable: true })
    EffectiveTo?: Date | null;

    @Field({ nullable: true })
    Notes?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Timesheet Schedules
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTimesheetScheduleViewResult {
    @Field(() => [mjBizAppsTasksTimesheetSchedule_])
    Results: mjBizAppsTasksTimesheetSchedule_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTimesheetSchedule_)
export class mjBizAppsTasksTimesheetScheduleResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTimesheetScheduleViewResult)
    async RunmjBizAppsTasksTimesheetScheduleViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetScheduleViewResult)
    async RunmjBizAppsTasksTimesheetScheduleViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetScheduleViewResult)
    async RunmjBizAppsTasksTimesheetScheduleDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Timesheet Schedules';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTimesheetSchedule_, { nullable: true })
    async mjBizAppsTasksTimesheetSchedule(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTimesheetSchedule_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Timesheet Schedules', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTimesheetSchedules')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Timesheet Schedules', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Timesheet Schedules', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTimesheetSchedule_)
    async CreatemjBizAppsTasksTimesheetSchedule(
        @Arg('input', () => CreatemjBizAppsTasksTimesheetScheduleInput) input: CreatemjBizAppsTasksTimesheetScheduleInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Timesheet Schedules', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTimesheetSchedule_)
    async UpdatemjBizAppsTasksTimesheetSchedule(
        @Arg('input', () => UpdatemjBizAppsTasksTimesheetScheduleInput) input: UpdatemjBizAppsTasksTimesheetScheduleInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Timesheet Schedules', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTimesheetSchedule_)
    async DeletemjBizAppsTasksTimesheetSchedule(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Timesheet Schedules', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Timesheets
//****************************************************************************
@ObjectType({ description: "Period timesheet header for a person, grouping task time entries across a date range for submission and approval." })
export class mjBizAppsTasksTimesheet_ {
    @Field({description: "Primary key for the timesheet."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The Person whose time entries are covered by this timesheet."}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true, description: "Inclusive start date of the timesheet period."}) 
    PeriodStart?: Date;
        
    @Field({nullable: true, description: "Inclusive end date of the timesheet period."}) 
    PeriodEnd?: Date;
        
    @Field({nullable: true, description: "Lifecycle status of the timesheet: Draft, Submitted, Approved, or Rejected."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "Timestamp when the timesheet was most recently submitted."}) 
    SubmittedAt?: Date;
        
    @Field({nullable: true, description: "The MemberJunction User who submitted the timesheet."}) 
    @MaxLength(36)
    SubmittedByUserID?: string;
        
    @Field(() => Int, {nullable: true, description: "Total minutes across all time entries attached to this timesheet."}) 
    TotalMinutes?: number;
        
    @Field(() => Int, {nullable: true, description: "Total billable minutes across all time entries attached to this timesheet."}) 
    BillableMinutes?: number;
        
    @Field({nullable: true, description: "Worker notes or comments submitted with the timesheet."}) 
    Notes?: string;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field({nullable: true}) 
    @MaxLength(100)
    SubmittedByUser?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheets
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksTimesheetInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    PeriodStart?: Date;

    @Field({ nullable: true })
    PeriodEnd?: Date;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    SubmittedAt: Date | null;

    @Field({ nullable: true })
    SubmittedByUserID: string | null;

    @Field(() => Int, { nullable: true })
    TotalMinutes?: number;

    @Field(() => Int, { nullable: true })
    BillableMinutes?: number;

    @Field({ nullable: true })
    Notes: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Timesheets
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksTimesheetInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    PeriodStart?: Date;

    @Field({ nullable: true })
    PeriodEnd?: Date;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    SubmittedAt?: Date | null;

    @Field({ nullable: true })
    SubmittedByUserID?: string | null;

    @Field(() => Int, { nullable: true })
    TotalMinutes?: number;

    @Field(() => Int, { nullable: true })
    BillableMinutes?: number;

    @Field({ nullable: true })
    Notes?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Timesheets
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksTimesheetViewResult {
    @Field(() => [mjBizAppsTasksTimesheet_])
    Results: mjBizAppsTasksTimesheet_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksTimesheet_)
export class mjBizAppsTasksTimesheetResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksTimesheetViewResult)
    async RunmjBizAppsTasksTimesheetViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetViewResult)
    async RunmjBizAppsTasksTimesheetViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksTimesheetViewResult)
    async RunmjBizAppsTasksTimesheetDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Timesheets';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksTimesheet_, { nullable: true })
    async mjBizAppsTasksTimesheet(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksTimesheet_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Timesheets', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwTimesheets')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Timesheets', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Timesheets', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksTimesheet_)
    async CreatemjBizAppsTasksTimesheet(
        @Arg('input', () => CreatemjBizAppsTasksTimesheetInput) input: CreatemjBizAppsTasksTimesheetInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Timesheets', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksTimesheet_)
    async UpdatemjBizAppsTasksTimesheet(
        @Arg('input', () => UpdatemjBizAppsTasksTimesheetInput) input: UpdatemjBizAppsTasksTimesheetInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Timesheets', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksTimesheet_)
    async DeletemjBizAppsTasksTimesheet(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Timesheets', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Video Providers
//****************************************************************************
@ObjectType({ description: "A video-conferencing provider a meeting can be hosted on: Zoom, Teams or Google Meet. Its secrets live in MemberJunction's credential store; the row holds only the driver and non-secret settings. Ships inactive until a host configures it." })
export class mjBizAppsTasksVideoProvider_ {
    @Field({description: "Primary key."}) 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The provider's display name. Unique."}) 
    @MaxLength(100)
    Name?: string;
        
    @Field({nullable: true, description: "A stable code apps refer to: ZOOM, TEAMS or GOOGLE_MEET. Unique."}) 
    @MaxLength(50)
    Code?: string;
        
    @Field({nullable: true, description: "The class the driver registers with MemberJunction's class factory under VideoProviderBase."}) 
    @MaxLength(255)
    DriverClass?: string;
        
    @Field({nullable: true, description: "What this provider is and when to use it."}) 
    Description?: string;
        
    @Field({nullable: true, description: "Font Awesome icon class shown beside the provider."}) 
    @MaxLength(100)
    IconClass?: string;
        
    @Field({nullable: true, description: "The MJ: Credentials record holding the provider's secrets, decrypted through CredentialEngine. Never stored here."}) 
    @MaxLength(36)
    CredentialID?: string;
        
    @Field({nullable: true, description: "JSON: settings that are not secret, such as the organizer account or default meeting options."}) 
    Configuration?: string;
        
    @Field(() => Boolean, {nullable: true, description: "When true, the driver can fetch a transcript of a recorded meeting."}) 
    SupportsTranscripts?: boolean;
        
    @Field(() => Boolean, {nullable: true, description: "When true, this is the provider a new virtual meeting uses unless its type says otherwise. One provider at most."}) 
    IsDefault?: boolean;
        
    @Field(() => Boolean, {nullable: true, description: "When true, the provider is configured and offered. Ships as 0."}) 
    IsActive?: boolean;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(200)
    Credential?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Video Providers
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksVideoProviderInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    DriverClass?: string;

    @Field({ nullable: true })
    Description: string | null;

    @Field({ nullable: true })
    IconClass: string | null;

    @Field({ nullable: true })
    CredentialID: string | null;

    @Field({ nullable: true })
    Configuration: string | null;

    @Field(() => Boolean, { nullable: true })
    SupportsTranscripts?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsDefault?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Video Providers
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksVideoProviderInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    Name?: string;

    @Field({ nullable: true })
    Code?: string;

    @Field({ nullable: true })
    DriverClass?: string;

    @Field({ nullable: true })
    Description?: string | null;

    @Field({ nullable: true })
    IconClass?: string | null;

    @Field({ nullable: true })
    CredentialID?: string | null;

    @Field({ nullable: true })
    Configuration?: string | null;

    @Field(() => Boolean, { nullable: true })
    SupportsTranscripts?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsDefault?: boolean;

    @Field(() => Boolean, { nullable: true })
    IsActive?: boolean;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Video Providers
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksVideoProviderViewResult {
    @Field(() => [mjBizAppsTasksVideoProvider_])
    Results: mjBizAppsTasksVideoProvider_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksVideoProvider_)
export class mjBizAppsTasksVideoProviderResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksVideoProviderViewResult)
    async RunmjBizAppsTasksVideoProviderViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksVideoProviderViewResult)
    async RunmjBizAppsTasksVideoProviderViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksVideoProviderViewResult)
    async RunmjBizAppsTasksVideoProviderDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Video Providers';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksVideoProvider_, { nullable: true })
    async mjBizAppsTasksVideoProvider(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksVideoProvider_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Video Providers', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwVideoProviders')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Video Providers', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Video Providers', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksVideoProvider_)
    async CreatemjBizAppsTasksVideoProvider(
        @Arg('input', () => CreatemjBizAppsTasksVideoProviderInput) input: CreatemjBizAppsTasksVideoProviderInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Video Providers', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksVideoProvider_)
    async UpdatemjBizAppsTasksVideoProvider(
        @Arg('input', () => UpdatemjBizAppsTasksVideoProviderInput) input: UpdatemjBizAppsTasksVideoProviderInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Video Providers', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksVideoProvider_)
    async DeletemjBizAppsTasksVideoProvider(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Video Providers', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Work Report Items
//****************************************************************************
@ObjectType({ description: "Individual line items in a WorkReport linking each accomplishment, next step, blocker, or at-risk item to its originating Task." })
export class mjBizAppsTasksWorkReportItem_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "Parent WorkReport that owns this line item."}) 
    @MaxLength(36)
    WorkReportID?: string;
        
    @Field({nullable: true, description: "Optional Task referenced by this report item."}) 
    @MaxLength(36)
    TaskID?: string;
        
    @Field({nullable: true, description: "Report section this line belongs to: Completed, InProgress, Next, Blockers, or AtRisk."}) 
    @MaxLength(50)
    Section?: string;
        
    @Field({nullable: true, description: "Concise description of the progress, next step, blocker, or risk for this line item."}) 
    Summary?: string;
        
    @Field(() => Int, {nullable: true, description: "Display order within the parent WorkReport (ascending)."}) 
    Sequence?: number;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    WorkReport?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Task?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Work Report Items
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksWorkReportItemInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    WorkReportID?: string;

    @Field({ nullable: true })
    TaskID: string | null;

    @Field({ nullable: true })
    Section?: string;

    @Field({ nullable: true })
    Summary?: string;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Work Report Items
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksWorkReportItemInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    WorkReportID?: string;

    @Field({ nullable: true })
    TaskID?: string | null;

    @Field({ nullable: true })
    Section?: string;

    @Field({ nullable: true })
    Summary?: string;

    @Field(() => Int, { nullable: true })
    Sequence?: number;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Work Report Items
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksWorkReportItemViewResult {
    @Field(() => [mjBizAppsTasksWorkReportItem_])
    Results: mjBizAppsTasksWorkReportItem_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksWorkReportItem_)
export class mjBizAppsTasksWorkReportItemResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksWorkReportItemViewResult)
    async RunmjBizAppsTasksWorkReportItemViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksWorkReportItemViewResult)
    async RunmjBizAppsTasksWorkReportItemViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksWorkReportItemViewResult)
    async RunmjBizAppsTasksWorkReportItemDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Work Report Items';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksWorkReportItem_, { nullable: true })
    async mjBizAppsTasksWorkReportItem(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksWorkReportItem_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Work Report Items', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwWorkReportItems')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Work Report Items', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Work Report Items', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksWorkReportItem_)
    async CreatemjBizAppsTasksWorkReportItem(
        @Arg('input', () => CreatemjBizAppsTasksWorkReportItemInput) input: CreatemjBizAppsTasksWorkReportItemInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Work Report Items', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksWorkReportItem_)
    async UpdatemjBizAppsTasksWorkReportItem(
        @Arg('input', () => UpdatemjBizAppsTasksWorkReportItemInput) input: UpdatemjBizAppsTasksWorkReportItemInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Work Report Items', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksWorkReportItem_)
    async DeletemjBizAppsTasksWorkReportItem(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Work Report Items', key, options, provider, userPayload, pubSub);
    }
    
}

//****************************************************************************
// ENTITY CLASS for MJ_BizApps_Tasks: Work Reports
//****************************************************************************
@ObjectType({ description: "Daily or periodic 15Five work reports summarizing what got done, what is next, blockers, and at-risk objectives for a person, drafted by their Chief of Staff and reviewed with supervisor feedback." })
export class mjBizAppsTasksWorkReport_ {
    @Field() 
    @MaxLength(36)
    ID: string;
        
    @Field({nullable: true, description: "The Person record whose work is summarized in this report."}) 
    @MaxLength(36)
    PersonID?: string;
        
    @Field({nullable: true, description: "Inclusive start date of the reporting window."}) 
    PeriodStart?: Date;
        
    @Field({nullable: true, description: "Inclusive end date of the reporting window."}) 
    PeriodEnd?: Date;
        
    @Field({nullable: true, description: "Optional concise headline for the report (e.g., Daily 15Five — 2026-11-09)."}) 
    @MaxLength(255)
    Title?: string;
        
    @Field({nullable: true, description: "Markdown body of the work report covering accomplishments, next priorities, blockers, and at-risk objectives."}) 
    Body?: string;
        
    @Field({nullable: true, description: "Lifecycle status of the report: Draft (awaiting author approval), Submitted (approved by author, awaiting supervisor review), or Reviewed (supervisor feedback recorded)."}) 
    @MaxLength(20)
    Status?: string;
        
    @Field({nullable: true, description: "Optional AI Agent Run that drafted this work report."}) 
    @MaxLength(36)
    AuthoredByAgentRunID?: string;
        
    @Field({nullable: true, description: "Feedback drafted by the supervisor Chief of Staff and approved/edited by the supervisor."}) 
    SupervisorFeedback?: string;
        
    @Field({nullable: true, description: "The supervisor Person record who reviewed and approved feedback on this report."}) 
    @MaxLength(36)
    ReviewedByPersonID?: string;
        
    @Field({nullable: true, description: "Timestamp when supervisor feedback was approved and recorded on this report."}) 
    ReviewedAt?: Date;
        
    @Field() 
    _mj__CreatedAt: Date;
        
    @Field() 
    _mj__UpdatedAt: Date;
        
    @Field({nullable: true, description: "Optional foreign key to an MJ: Artifacts (MJ Doc) record backing this work report. Enables Category A MJ Doc authoring and versioning while preserving legacy Body for backward compatibility."}) 
    @MaxLength(36)
    ArtifactID?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    Person?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    AuthoredByAgentRun?: string;
        
    @Field({nullable: true}) 
    @MaxLength(250)
    ReviewedByPerson?: string;
        
    @Field({nullable: true}) 
    @MaxLength(255)
    Artifact?: string;
        
    @Field(() => [String], { nullable: true, description: `Field-level security: when non-null, the fields on this entity the calling user may read. Any other field arriving as null was withheld by the server rather than genuinely empty. Null for callers with no field restrictions.` })
    ReadableFields___?: string[];
        
}

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Work Reports
//****************************************************************************
@InputType()
export class CreatemjBizAppsTasksWorkReportInput {
    @Field({ nullable: true })
    ID?: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    PeriodStart?: Date;

    @Field({ nullable: true })
    PeriodEnd?: Date;

    @Field({ nullable: true })
    Title: string | null;

    @Field({ nullable: true })
    Body?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    AuthoredByAgentRunID: string | null;

    @Field({ nullable: true })
    SupervisorFeedback: string | null;

    @Field({ nullable: true })
    ReviewedByPersonID: string | null;

    @Field({ nullable: true })
    ReviewedAt: Date | null;

    @Field({ nullable: true })
    ArtifactID: string | null;

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    

//****************************************************************************
// INPUT TYPE for MJ_BizApps_Tasks: Work Reports
//****************************************************************************
@InputType()
export class UpdatemjBizAppsTasksWorkReportInput {
    @Field()
    ID: string;

    @Field({ nullable: true })
    PersonID?: string;

    @Field({ nullable: true })
    PeriodStart?: Date;

    @Field({ nullable: true })
    PeriodEnd?: Date;

    @Field({ nullable: true })
    Title?: string | null;

    @Field({ nullable: true })
    Body?: string;

    @Field({ nullable: true })
    Status?: string;

    @Field({ nullable: true })
    AuthoredByAgentRunID?: string | null;

    @Field({ nullable: true })
    SupervisorFeedback?: string | null;

    @Field({ nullable: true })
    ReviewedByPersonID?: string | null;

    @Field({ nullable: true })
    ReviewedAt?: Date | null;

    @Field({ nullable: true })
    ArtifactID?: string | null;

    @Field(() => [KeyValuePairInput], { nullable: true })
    OldValues___?: KeyValuePairInput[];

    @Field(() => RestoreContextInput, { nullable: true })
    RestoreContext___?: RestoreContextInput;
}
    
//****************************************************************************
// RESOLVER for MJ_BizApps_Tasks: Work Reports
//****************************************************************************
@ObjectType()
export class RunmjBizAppsTasksWorkReportViewResult {
    @Field(() => [mjBizAppsTasksWorkReport_])
    Results: mjBizAppsTasksWorkReport_[];

    @Field(() => String, {nullable: true})
    UserViewRunID?: string;

    @Field(() => Int, {nullable: true})
    RowCount: number;

    @Field(() => Int, {nullable: true})
    TotalRowCount: number;

    @Field(() => Int, {nullable: true})
    ExecutionTime: number;

    @Field({nullable: true})
    ErrorMessage?: string;

    @Field(() => Boolean, {nullable: false})
    Success: boolean;
}

@Resolver(mjBizAppsTasksWorkReport_)
export class mjBizAppsTasksWorkReportResolver extends ResolverBase {
    @Query(() => RunmjBizAppsTasksWorkReportViewResult)
    async RunmjBizAppsTasksWorkReportViewByID(@Arg('input', () => RunViewByIDInput) input: RunViewByIDInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByIDGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksWorkReportViewResult)
    async RunmjBizAppsTasksWorkReportViewByName(@Arg('input', () => RunViewByNameInput) input: RunViewByNameInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        return super.RunViewByNameGeneric(input, provider, userPayload, pubSub);
    }

    @Query(() => RunmjBizAppsTasksWorkReportViewResult)
    async RunmjBizAppsTasksWorkReportDynamicView(@Arg('input', () => RunDynamicViewInput) input: RunDynamicViewInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        input.EntityName = 'MJ_BizApps_Tasks: Work Reports';
        return super.RunDynamicViewGeneric(input, provider, userPayload, pubSub);
    }
    @Query(() => mjBizAppsTasksWorkReport_, { nullable: true })
    async mjBizAppsTasksWorkReport(@Arg('ID', () => String) ID: string, @Ctx() { userPayload, providers }: AppContext, @PubSub() pubSub: PubSubEngine): Promise<mjBizAppsTasksWorkReport_ | null> {
        this.CheckUserReadPermissions('MJ_BizApps_Tasks: Work Reports', userPayload);
        const provider = GetReadOnlyProvider(providers, { allowFallbackToReadWrite: true });
        const sSQL = `SELECT * FROM ${provider.QuoteSchemaAndView('__mj_BizAppsTasks', 'vwWorkReports')} WHERE ${provider.QuoteIdentifier('ID')}=${provider.BuildParameterPlaceholder(0)} ` + this.getRowLevelSecurityWhereClause(provider, 'MJ_BizApps_Tasks: Work Reports', userPayload, EntityPermissionType.Read, 'AND');
        const rows = await provider.ExecuteSQL(sSQL, [ID], undefined, this.GetUserFromPayload(userPayload));
        const result = await this.MapFieldNamesToCodeNames('MJ_BizApps_Tasks: Work Reports', rows && rows.length > 0 ? rows[0] : null, this.GetUserFromPayload(userPayload));
        return result;
    }
    
    @Mutation(() => mjBizAppsTasksWorkReport_)
    async CreatemjBizAppsTasksWorkReport(
        @Arg('input', () => CreatemjBizAppsTasksWorkReportInput) input: CreatemjBizAppsTasksWorkReportInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.CreateRecord('MJ_BizApps_Tasks: Work Reports', input, provider, userPayload, pubSub)
    }
        
    @Mutation(() => mjBizAppsTasksWorkReport_)
    async UpdatemjBizAppsTasksWorkReport(
        @Arg('input', () => UpdatemjBizAppsTasksWorkReportInput) input: UpdatemjBizAppsTasksWorkReportInput,
        @Ctx() { providers, userPayload }: AppContext,
        @PubSub() pubSub: PubSubEngine
    ) {
        const provider = GetReadWriteProvider(providers);
        return this.UpdateRecord('MJ_BizApps_Tasks: Work Reports', input, provider, userPayload, pubSub);
    }
    
    @Mutation(() => mjBizAppsTasksWorkReport_)
    async DeletemjBizAppsTasksWorkReport(@Arg('ID', () => String) ID: string, @Arg('options___', () => DeleteOptionsInput) options: DeleteOptionsInput, @Ctx() { providers, userPayload }: AppContext, @PubSub() pubSub: PubSubEngine) {
        const provider = GetReadWriteProvider(providers);
        const key = new CompositeKey([{FieldName: 'ID', Value: ID}]);
        return this.DeleteRecord('MJ_BizApps_Tasks: Work Reports', key, options, provider, userPayload, pubSub);
    }
    
}