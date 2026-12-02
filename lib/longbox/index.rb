require 'fileutils'
require 'sqlite3'

module Longbox
  # The SQLite index of a library's issues, with FTS5 full-text search.
  #
  # Derived data: it can always be rebuilt by scanning. It outlives unreachable content roots,
  # so their issues can still be browsed and searched.
  class Index
    FILENAME = 'index.sqlite3'.freeze

    # How long to wait for another connection's lock, in milliseconds
    BUSY_TIMEOUT = 5_000

    SCHEMA = <<~SQL.freeze
      CREATE TABLE IF NOT EXISTS roots (id TEXT PRIMARY KEY, path TEXT NOT NULL, last_scanned TEXT);

      CREATE TABLE IF NOT EXISTS issues (
        id INTEGER PRIMARY KEY,
        root TEXT NOT NULL, path TEXT NOT NULL,
        size INTEGER NOT NULL, mtime REAL NOT NULL, added REAL, fingerprint TEXT NOT NULL, format TEXT NOT NULL,
        metadata_source TEXT NOT NULL,
        series TEXT, number TEXT, volume INTEGER, year INTEGER, month INTEGER, title TEXT,
        publisher TEXT, imprint TEXT, writer TEXT, penciller TEXT, inker TEXT, colorist TEXT, letterer TEXT,
        cover_artist TEXT, editor TEXT, summary TEXT, genre TEXT, tags TEXT, characters TEXT, teams TEXT,
        story_arc TEXT, web TEXT, page_count INTEGER, manga TEXT, age_rating TEXT,
        metron TEXT, comic_vine TEXT, gcd TEXT,
        UNIQUE (root, path)
      );

      CREATE VIRTUAL TABLE IF NOT EXISTS issues_fts USING fts5(
        series, title, publisher, writer, penciller, inker, colorist, cover_artist, summary,
        characters, teams, story_arc, genre, tags, path,
        content='issues', content_rowid='id'
      );

      CREATE TRIGGER IF NOT EXISTS issues_fts_insert AFTER INSERT ON issues BEGIN
        INSERT INTO issues_fts (
          rowid, series, title, publisher, writer, penciller, inker, colorist, cover_artist, summary,
          characters, teams, story_arc, genre, tags, path
        ) VALUES (
          new.id, new.series, new.title, new.publisher, new.writer, new.penciller, new.inker, new.colorist,
          new.cover_artist, new.summary, new.characters, new.teams, new.story_arc, new.genre, new.tags, new.path
        );
      END;

      CREATE TRIGGER IF NOT EXISTS issues_fts_delete AFTER DELETE ON issues BEGIN
        INSERT INTO issues_fts (
          issues_fts, rowid, series, title, publisher, writer, penciller, inker, colorist, cover_artist, summary,
          characters, teams, story_arc, genre, tags, path
        ) VALUES (
          'delete', old.id, old.series, old.title, old.publisher, old.writer, old.penciller, old.inker, old.colorist,
          old.cover_artist, old.summary, old.characters, old.teams, old.story_arc, old.genre, old.tags, old.path
        );
      END;

      CREATE TRIGGER IF NOT EXISTS issues_fts_update AFTER UPDATE ON issues BEGIN
        INSERT INTO issues_fts (
          issues_fts, rowid, series, title, publisher, writer, penciller, inker, colorist, cover_artist, summary,
          characters, teams, story_arc, genre, tags, path
        ) VALUES (
          'delete', old.id, old.series, old.title, old.publisher, old.writer, old.penciller, old.inker, old.colorist,
          old.cover_artist, old.summary, old.characters, old.teams, old.story_arc, old.genre, old.tags, old.path
        );
        INSERT INTO issues_fts (
          rowid, series, title, publisher, writer, penciller, inker, colorist, cover_artist, summary,
          characters, teams, story_arc, genre, tags, path
        ) VALUES (
          new.id, new.series, new.title, new.publisher, new.writer, new.penciller, new.inker, new.colorist,
          new.cover_artist, new.summary, new.characters, new.teams, new.story_arc, new.genre, new.tags, new.path
        );
      END;
    SQL

    # Every column but id, in the table's order.
    COLUMNS = (Issue.members - [:id]).freeze

    attr_reader :path

    def initialize path:
      @path = File.expand_path path

      FileUtils.mkdir_p File.dirname(@path)
      database.execute_batch SCHEMA
      add_added_column
    end

    def issues
      select 'SELECT * FROM issues ORDER BY root, path'
    end

    def find root:, path:
      select('SELECT * FROM issues WHERE root = ? AND path = ?', [root, path]).first
    end

    # Adds the issue, or replaces the one at its root and path, keeping that one's id and when it
    # was added. A new issue was added when given, or else now.
    def save issue
      first_seen   = issue.with(added: issue.added || Time.now.to_f)
      columns      = COLUMNS.join ', '
      placeholders = COLUMNS.map { '?' }.join ', '
      updates      = (COLUMNS - [:added]).map { "#{it} = excluded.#{it}" }.join ', '
      values       = COLUMNS.map { first_seen.to_h.fetch it }

      database.execute <<~SQL, values
        INSERT INTO issues (#{columns}) VALUES (#{placeholders})
        ON CONFLICT (root, path) DO UPDATE SET #{updates}
      SQL
    end

    def delete root:, path:
      database.execute 'DELETE FROM issues WHERE root = ? AND path = ?', [root, path]
    end

    # { path => { added:, fingerprint:, mtime:, size: } } for each issue in the root.
    def files root:
      rows = database.execute 'SELECT path, size, mtime, added, fingerprint FROM issues WHERE root = ?', [root]

      rows.to_h do |row|
        [row['path'], { added: row['added'], fingerprint: row['fingerprint'], mtime: row['mtime'], size: row['size'] }]
      end
    end

    # The ids of issues matching an FTS5 query.
    def full_text_ids query
      rows = database.execute 'SELECT rowid FROM issues_fts WHERE issues_fts MATCH ? ORDER BY rowid', [query]

      rows.map { it['rowid'] }
    end

    # Every indexed file's fingerprint, once each
    def fingerprints
      database.execute('SELECT DISTINCT fingerprint FROM issues').map { it['fingerprint'] }
    end

    # { [series, volume] => the earliest year } for each series and volume with a year.
    def first_years
      rows = database.execute <<~SQL
        SELECT series, volume, MIN(year) AS year FROM issues
        WHERE series IS NOT NULL AND year IS NOT NULL
        GROUP BY series, volume
      SQL

      rows.to_h { [[it['series'], it['volume']], it['year']] }
    end

    def scanned root:, path:, at:
      database.execute <<~SQL, [root, path, at]
        INSERT INTO roots (id, path, last_scanned) VALUES (?, ?, ?)
        ON CONFLICT (id) DO UPDATE SET path = excluded.path, last_scanned = excluded.last_scanned
      SQL
    end

    def roots
      rows = database.execute 'SELECT id, path, last_scanned FROM roots ORDER BY id'

      rows.map { { id: it['id'], last_scanned: it['last_scanned'], path: it['path'] } }
    end

    # Issues from a query on the issues table.
    def select sql, binds = []
      database.execute(sql, binds).map { issue_from it }
    end

    def transaction(&) = database.transaction(&)

    def close = database.close

    # In milliseconds
    def busy_timeout = database.get_first_value('PRAGMA busy_timeout')

    private

    # WAL, so a server's reads don't fail while a scan commits, and a wait of up to
    # BUSY_TIMEOUT milliseconds for another connection's lock
    def database
      @database ||= SQLite3::Database.new(path, results_as_hash: true).tap do |opened|
        opened.busy_timeout = BUSY_TIMEOUT
        opened.execute 'PRAGMA journal_mode = WAL'
      end
    end

    # An index made before `added` was kept gets it, filled from each file's modified time
    def add_added_column
      columns = database.execute('PRAGMA table_info(issues)').map { it['name'] }
      return if columns.include? 'added'

      database.execute 'ALTER TABLE issues ADD COLUMN added REAL'
      database.execute 'UPDATE issues SET added = mtime'
    end

    def issue_from row
      Issue.new(
        id:              row['id'],
        root:            row['root'],
        path:            row['path'],
        size:            row['size'],
        mtime:           row['mtime'],
        added:           row['added'],
        fingerprint:     row['fingerprint'],
        format:          row['format'],
        metadata_source: row['metadata_source'],
        series:          row['series'],
        number:          row['number'],
        volume:          row['volume'],
        year:            row['year'],
        month:           row['month'],
        title:           row['title'],
        publisher:       row['publisher'],
        imprint:         row['imprint'],
        writer:          row['writer'],
        penciller:       row['penciller'],
        inker:           row['inker'],
        colorist:        row['colorist'],
        letterer:        row['letterer'],
        cover_artist:    row['cover_artist'],
        editor:          row['editor'],
        summary:         row['summary'],
        genre:           row['genre'],
        tags:            row['tags'],
        characters:      row['characters'],
        teams:           row['teams'],
        story_arc:       row['story_arc'],
        web:             row['web'],
        page_count:      row['page_count'],
        manga:           row['manga'],
        age_rating:      row['age_rating'],
        metron:          row['metron'],
        comic_vine:      row['comic_vine'],
        gcd:             row['gcd']
      )
    end
  end
end
