abstract final class LearningTrackStrings {
  static const create = 'Create';
  static const createTitle = 'Create Learning Track';
  static const detailTitle = 'Learning Track';
  static const details = 'Details';
  static const content = 'Content';
  static const seat = 'Seat Profile';
  static const trigger = 'Start Trigger';
  static const chooseSeat = 'Choose a seat profile';
  static const chooseTrigger = 'Choose when the track starts';
  static const days = 'Days to Finish';
  static const daysHint = 'Max 30 days';
  static const percentage = 'Passing Score';
  static const percentageHint = '80%';
  static const percentSign = '%';
  static const name = 'Learning Track Name';
  static const save = 'Save';
  static const saveTrack = 'Create Track';
  static const saveChanges = 'Save Changes';
  static const deleteTrack = 'Delete Track';
  static const deleteTrackDescription =
      'Are you sure you want to delete this learning track?';
  static const discardTitle = 'Discard changes?';
  static const discardDescription = 'Your unsaved changes will be lost.';
  static const discard = 'Discard';
  static const cancel = 'Cancel';
  static const delete = 'Delete';
  static const retry = 'Retry';
  static const addBreak = 'Add Break';
  static const addLesson = 'Add Lesson';
  static const noContent = 'No lessons or breaks yet';
  static const moveUp = 'Move Up';
  static const moveDown = 'Move Down';
  static const lmsDrive = 'LMS Drive';
  static const seatLessons = 'Seat Lessons';
  static const generalLessons = 'General Lessons';
  static const category = 'Category';
  static const description = 'Description';
  static const allCategories = 'All Categories';
  static const allDescriptions = 'All Descriptions';
  static const searchSeats = 'Search seat profiles';
  static const sortMilestone = 'Sort by milestone';
  static const noLessons = 'No lessons found.';
  static const searchLessons = 'Search lessons';
  static const noMatchingLessons = 'No lessons match your search.';
  static const noMatchingOptions = 'No matching options.';
  static const noSeats = 'No seat profiles are available.';
  static const lessonAdded = 'Already in this track';
  static const lessonNoQuizQuestions = 'Lesson has no quiz questions';
  static const lessonTitleFallback = 'Untitled Lesson';
  static const editBreak = 'Edit Break';
  static const breakTitle = 'Break Title';
  static const breakDescription = 'Break Description';
  static const edit = 'Edit';
  static const remove = 'Remove';
  static const preview = 'Preview';
  static const lessonsList = 'Lessons List';
  static const previous = 'Previous';
  static const next = 'Next';
  static const viewLesson = 'View Lesson';
  static const requiredName = 'Track name is required.';
  static const requiredSeat = 'Seat profile is required.';
  static const requiredTrigger = 'Trigger is required.';
  static const requiredDays = 'Enter a number from 1 to 30.';
  static const requiredPercentage = 'Enter a percentage from 0 to 100.';
  static const requiredContent = 'Add at least one lesson or break.';
  static const loadFailed = 'Couldn’t load the learning track. Try again.';
  static const schedulesFailed = 'Couldn’t check the schedules for this seat.';
  static const lessonFiltersFailed = 'Couldn’t load lesson filters.';
  static const lessonsFailed = 'Couldn’t load lessons.';
  static const saveFailed = 'Couldn’t save the learning track. Try again.';
  static const deleteFailed = 'Couldn’t delete the learning track. Try again.';
  static const scheduleExists =
      'A learning track already exists for this trigger.';
  static const viewExisting = 'View existing track';
  static const status = 'Status';
  static const catalog = 'Compliances';
  static const mine = 'My Compliances';
  static const compliant = 'Compliant';
  static const nonCompliant = 'Non-Compliant';
  static const pending = 'Pending';
  static const inProgress = 'In Progress';
  static const due = 'Due';
  static const cancelled = 'Cancelled';
  static const extendedDeadline = 'Extended Deadline';
  static const all = 'All';
  static const filters = 'Filters';
  static const startType = 'Start Type';
  static const startOn = 'Start On';
  static const deadline = 'Deadline';
  static const schedule = 'Schedule';
  static const overdue = 'Overdue';
  static const finished = 'Finished';
  static const trackLength = 'Track Length';
  static const searchTeam = 'Search Employee';
  static const searchTrack = 'Search Learning Track';
  static const noTeam = 'No matching team members.';
  static const noCatalog = 'No learning tracks found.';
  static const noAssignments = 'No learning tracks assigned.';
  static const noRecipients = 'No team members are available for this seat.';
  static const unknownMember = 'Team Member';
  static const viewAll = 'View All';
  static const editTrack = 'Edit Learning Track';
  static const loadMore = 'Load More';
  static const actions = 'Actions';
  static const viewResults = 'View Results';
  static const memberAssignments = 'Track Assignments';
  static const overallStatus = 'Overall Status';
  static const noResults = 'No lesson results are available.';
  static const passed = 'Passed';
  static const failed = 'Failed';
  static const extendDeadline = 'Extend Deadline';
  static const chooseDeadline = 'Select New Deadline';
  static const cancelAssignment = 'Cancel Assignment';
  static const cancelAssignmentPrompt =
      "Are you sure to cancel this member's learning assignment?";
  static const keepAssignment = 'Keep It';
  static const assign = 'Assign';
  static const sendTo = 'Send To';
  static const sendNow = 'Send Now';
  static const reassign = 'Re Assign';
  static const reassignTitle = 'Re Assign Learning Track Compliance';
  static const reassignPrompt =
      'This learning track compliance has already been assigned to this profile.\n'
      'Would you like to cancel the existing assignment and re-assign it?';
  static const statusLoadFailed = 'Couldn’t load your team’s learning status.';
  static const catalogLoadFailed = 'Couldn’t load learning tracks.';
  static const assignmentsLoadFailed =
      'Couldn’t load assigned learning tracks.';
  static const resultsLoadFailed = 'Couldn’t load the track results.';
  static const recipientsLoadFailed = 'Couldn’t load team members.';
  static const assignmentSaveFailed =
      'Couldn’t update the learning track assignment.';
  static const accessRestricted = 'You cannot access this compliance';
  static const restricted = 'Restricted';

  static const statuses = <String, String>{
    'compliant': compliant,
    'non compliant': nonCompliant,
    'in progress': inProgress,
    'pending': pending,
    'due by': due,
    'cancelled': cancelled,
    'extended deadline': extendedDeadline,
  };

  static String countOfTeam(int count, int total) => '$count / $total';
  static String nonComplianceCount(int count) => '$count non-compliant';
  static String catalogFieldLabel(String label) => '$label: ';
  static String finishInDays(int days) => '$days ${days == 1 ? 'Day' : 'Days'}';
  static String usedInTracks(int count) =>
      'Used in $count ${count == 1 ? 'track' : 'tracks'}';
  static String resultPercent(int percentage) => '$percentage%';
  static String average(int percentage) => 'Total Average: $percentage%';
  static String lessonResult(String status, int? percentage) =>
      percentage == null ? status : '$status ${resultPercent(percentage)}';

  static const triggers = <String, String>{
    'on_hire_date': 'On Hire',
    '30_days_post_hire': 'On Day 30',
    '60_days_post_hire': 'On Day 60',
    '90_days_post_hire': 'On Day 90',
    'every_90_days_after_90_days_post_hire':
        'Every 90 Days After 90 Days Post Hire',
    'every_180_days_after_90_days_post_hire':
        'Every 180 Days After 90 Days Post Hire',
    'every_365_days_after_90_days_post_hire':
        'Every 365 Days After 90 Days Post Hire',
    'no_automation': 'Assign as needed',
  };

  static String addSelectedLessons(int count) => count == 0
      ? addLesson
      : 'Add $count ${count == 1 ? 'Lesson' : 'Lessons'}';

  static String itemPosition(int index, int count) => '${index + 1} of $count';

  static String duration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return minutes == 0 ? '$remainder sec' : '$minutes min $remainder sec';
  }

  static String lessonDetails(int seconds, int questionCount) =>
      questionCount == 0
      ? duration(seconds)
      : '${duration(seconds)} · $questionCount ${questionCount == 1 ? 'question' : 'questions'}';
}
