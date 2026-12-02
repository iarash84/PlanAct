/// Raw SQL extension tables avoid coupling the application API to Drift rows.
/// No legacy row is designated during creation or migration.
abstract final class PrimaryReportTagSchema {
  static const declarations = <String>[
    '''CREATE TABLE primary_report_tag_history (
      transaction_id TEXT NOT NULL REFERENCES account_entries(id),
      revision INTEGER NOT NULL CHECK(revision > 0),
      before_tag_id TEXT,
      after_tag_id TEXT,
      reason TEXT NOT NULL CHECK(reason IN ('selection', 'membership_removed', 'correction')),
      PRIMARY KEY(transaction_id, revision)
    )''',
    '''CREATE TABLE primary_report_tags (
      transaction_id TEXT NOT NULL PRIMARY KEY REFERENCES account_entries(id),
      tag_id TEXT,
      revision INTEGER NOT NULL CHECK(revision > 0),
      FOREIGN KEY(transaction_id, revision) REFERENCES primary_report_tag_history(transaction_id, revision)
    )''',
    '''CREATE TRIGGER primary_report_tag_history_no_update BEFORE UPDATE ON primary_report_tag_history
      BEGIN SELECT RAISE(ABORT, 'Primary report tag history is append-only'); END''',
    '''CREATE TRIGGER primary_report_tag_history_no_delete BEFORE DELETE ON primary_report_tag_history
      BEGIN SELECT RAISE(ABORT, 'Primary report tag history is append-only'); END''',
    '''CREATE TRIGGER primary_report_tag_history_validate BEFORE INSERT ON primary_report_tag_history
      WHEN NEW.revision <> COALESCE((SELECT MAX(revision) FROM primary_report_tag_history WHERE transaction_id = NEW.transaction_id), 0) + 1
        OR NEW.before_tag_id IS NOT (SELECT after_tag_id FROM primary_report_tag_history WHERE transaction_id = NEW.transaction_id ORDER BY revision DESC LIMIT 1)
        OR NOT EXISTS (SELECT 1 FROM account_entries WHERE id = NEW.transaction_id AND type IN (1, 2))
        OR (NEW.after_tag_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM account_entry_tags WHERE account_entry_id = NEW.transaction_id AND tag_id = NEW.after_tag_id))
      BEGIN SELECT RAISE(ABORT, 'Invalid primary report tag history'); END''',
    '''CREATE TRIGGER primary_report_tag_head_insert BEFORE INSERT ON primary_report_tags
      WHEN NOT EXISTS (SELECT 1 FROM primary_report_tag_history WHERE transaction_id = NEW.transaction_id AND revision = NEW.revision AND after_tag_id IS NEW.tag_id)
        OR NEW.revision <> (SELECT MAX(revision) FROM primary_report_tag_history WHERE transaction_id = NEW.transaction_id)
      BEGIN SELECT RAISE(ABORT, 'Invalid primary report tag head'); END''',
    '''CREATE TRIGGER primary_report_tag_head_update BEFORE UPDATE ON primary_report_tags
      WHEN NEW.transaction_id <> OLD.transaction_id OR NEW.revision <> OLD.revision + 1
        OR NOT EXISTS (SELECT 1 FROM primary_report_tag_history WHERE transaction_id = NEW.transaction_id AND revision = NEW.revision AND after_tag_id IS NEW.tag_id)
      BEGIN SELECT RAISE(ABORT, 'Invalid primary report tag head'); END''',
    '''CREATE TRIGGER primary_report_tag_head_no_delete BEFORE DELETE ON primary_report_tags
      BEGIN SELECT RAISE(ABORT, 'Primary report tag head cannot be deleted'); END''',
    '''CREATE TRIGGER primary_report_tag_membership_removed BEFORE DELETE ON account_entry_tags
      WHEN EXISTS (SELECT 1 FROM primary_report_tags WHERE transaction_id = OLD.account_entry_id AND tag_id = OLD.tag_id)
      BEGIN
        INSERT INTO primary_report_tag_history(transaction_id, revision, before_tag_id, after_tag_id, reason)
          SELECT transaction_id, revision + 1, tag_id, NULL, 'membership_removed' FROM primary_report_tags WHERE transaction_id = OLD.account_entry_id;
        UPDATE primary_report_tags SET tag_id = NULL, revision = revision + 1 WHERE transaction_id = OLD.account_entry_id;
      END''',
  ];
}
