class CreateFeatures < ActiveRecord::Migration[7.1]
  def change
    create_table :features do |t|
      t.string :artist_name
      t.string :project_name
      t.date :release_date
      t.integer :project_type
      t.string :demo_link
      t.text :note_about_sfx

      t.timestamps
    end
  end
end
