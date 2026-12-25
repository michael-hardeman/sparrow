package Sparrow.Stores is

   type Session_Table is limited interface;

   function Read (This : Session_Table; Id : String) return String is abstract;

   procedure Write
     (This    : in out Session_Table;
      Id      : String;
      User    : String;
      Data    : String;
      Expires : Long_Long_Integer) is abstract;

   procedure Delete (This : in out Session_Table; Id : String) is abstract;
   procedure Delete_User (This : in out Session_Table; User : String) is abstract;

   type Session_Table_Access is access all Session_Table'Class;

   type Bucket_Store is limited interface;

   procedure Take
     (This        : in out Bucket_Store;
      Key         : String;
      Rate        : Long_Float;
      Burst       : Positive;
      Allowed     : out Boolean;
      Retry_After : out Natural) is abstract;

   type Bucket_Store_Access is access all Bucket_Store'Class;

end Sparrow.Stores;
