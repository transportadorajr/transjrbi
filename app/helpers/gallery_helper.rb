module GalleryHelper
  def gallery_storage_ready?(tenant)
    R2.disk? || R2.configured?(tenant)
  end
end
