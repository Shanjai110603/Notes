import 'package:flutter/material.dart';

class NoteTemplate {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final String defaultTitle;
  final String content;
  final bool isChecklist;
  final List<String> checklistTasks;

  const NoteTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.defaultTitle,
    required this.content,
    this.isChecklist = false,
    this.checklistTasks = const [],
  });
}

/// Collection of pre-configured structured note templates with pure visual content.
class BuiltInTemplates {
  static const List<NoteTemplate> templates = [
    NoteTemplate(
      id: 'quick_note',
      name: 'Quick Note',
      description: 'Capture a quick thought or idea',
      icon: Icons.lightbulb_outline,
      defaultTitle: 'Quick Note',
      content: 'Write your thoughts here...',
    ),
    NoteTemplate(
      id: 'shopping_list',
      name: 'Shopping List',
      description: 'Categorized grocery and household shopping checklist',
      icon: Icons.shopping_cart_outlined,
      defaultTitle: 'Shopping List',
      content: '''Apples / Bananas
Leafy greens
Olive oil
Coffee / Tea
Dish soap''',
      isChecklist: true,
      checklistTasks: [
        'Apples / Bananas',
        'Leafy greens',
        'Olive oil',
        'Coffee / Tea',
        'Dish soap',
      ],
    ),
    NoteTemplate(
      id: 'task_checklist',
      name: 'Task Checklist',
      description: 'Structured interactive checklist for projects and errands',
      icon: Icons.checklist_outlined,
      defaultTitle: 'Checklist',
      content: '''First priority task
Secondary deliverable
Follow up with team''',
      isChecklist: true,
      checklistTasks: [
        'First priority task',
        'Secondary deliverable',
        'Follow up with team',
      ],
    ),
    NoteTemplate(
      id: 'daily_journal',
      name: 'Daily Journal',
      description: 'Daily reflection, gratitude, and intentions',
      icon: Icons.calendar_today_outlined,
      defaultTitle: 'Daily Journal',
      content: '''Daily Intentions
- Primary focus today: 
- Secondary task: 

Gratitude
1. 
2. 
3. 

Evening Reflections
- What went well today?
- What can be improved tomorrow?
''',
    ),
    NoteTemplate(
      id: 'meeting_notes',
      name: 'Meeting Notes',
      description: 'Agenda, attendees, key decisions, and action items',
      icon: Icons.groups_outlined,
      defaultTitle: 'Meeting',
      content: '''Date: 
Attendees: 
Location: 

Agenda
1. 
2. 

Discussion Notes
- 

Key Decisions
- 

Action Items
- Task 1
- Task 2
''',
    ),
    NoteTemplate(
      id: 'study_notes',
      name: 'Study Notes',
      description: 'Cornell note style with core concepts, notes, and summary',
      icon: Icons.school_outlined,
      defaultTitle: 'Study Notes',
      content: '''Subject: 
Topic: 
References: 

Core Concepts & Questions
- Key Term / Question: 
  Explanation: 

Lecture & Reading Notes
- Detailed points: 

Summary Takeaway
Summarize the main takeaway in 2-3 sentences.
''',
    ),
    NoteTemplate(
      id: 'project_notes',
      name: 'Project Notes',
      description: 'Project goals, milestones, timeline, and deliverables',
      icon: Icons.work_outline,
      defaultTitle: 'Project Plan',
      content: '''Project Overview
Objective: 
Owner: 
Target Completion: 

Milestones
- Phase 1: Planning & Specs
- Phase 2: Implementation & Tests
- Phase 3: Review & Delivery

Resources & Links
- 

Risks & Mitigations
- Risk: 
  Mitigation: 
''',
    ),
    NoteTemplate(
      id: 'reading_notes',
      name: 'Reading Notes',
      description: 'Book or article summary, favorite quotes, and insights',
      icon: Icons.menu_book_outlined,
      defaultTitle: 'Book Notes',
      content: '''Title: 
Author: 
Rating: ⭐⭐⭐⭐⭐

Synopsis
Brief summary of the core thesis.

Key Insights
1. 
2. 
3. 

Memorable Quotes
"Quote here"

Personal Application
How will this influence your thinking or habits?
''',
    ),
    NoteTemplate(
      id: 'travel_planning',
      name: 'Travel Planning',
      description: 'Itinerary, bookings, packing list, and destinations',
      icon: Icons.flight_takeoff_outlined,
      defaultTitle: 'Trip Plan',
      content: '''Destination: 
Dates: 
Transit: 
Accommodation: 

Packing Essentials
- Passport / ID & Tickets
- Chargers & Adapters
- Medications

Daily Itinerary
- Day 1: Arrival & check-in
- Day 2: Exploring & main attractions
- Day 3: Day trip & activities
''',
    ),
    NoteTemplate(
      id: 'personal_goals',
      name: 'Personal Goals',
      description: 'SMART goals, habit tracking, and progress metrics',
      icon: Icons.flag_outlined,
      defaultTitle: 'My Goal',
      content: '''Goal Definition
Specific Goal: 
Why it matters: 

Metrics & Checkpoints
- Target Metric: 
- Current Baseline: 

Action Plan
- Habit / Weekly Action: 
- Milestone 1 checkpoint: 
- Milestone 2 checkpoint: 
''',
    ),
  ];
}
