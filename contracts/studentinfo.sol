// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title Student Records Management System
 * @dev A decentralized system for storing and managing student academic records
 * @author Your Name
 */
contract Project {
    
    // State variables
    address public owner;
    uint256 public totalStudents;
    uint256 public totalInstitutions;
    
    // Enums
    enum StudentStatus { Active, Graduated, Suspended, Dropped }
    enum GradeLevel { Elementary, MiddleSchool, HighSchool, Undergraduate, Graduate, Doctorate }
    
    // Structs
    struct Student {
        uint256 studentId;
        string firstName;
        string lastName;
        string email;
        uint256 dateOfBirth;
        string institution;
        GradeLevel gradeLevel;
        StudentStatus status;
        uint256 enrollmentDate;
        uint256 gpa; // Stored as integer (e.g., 350 = 3.50 GPA)
        bool exists;
    }
    
    struct Course {
        string courseCode;
        string courseName;
        uint256 credits;
        uint256 grade; // Stored as integer (e.g., 85 = 85%)
        string semester;
        uint256 year;
        bool completed;
    }
    
    struct Institution {
        string name;
        string location;
        address authorizedAddress;
        bool isActive;
        uint256 studentCount;
    }
    
    // Mappings
    mapping(uint256 => Student) public students;
    mapping(uint256 => mapping(string => Course)) public studentCourses; // studentId => courseCode => Course
    mapping(uint256 => string[]) public studentCoursesList; // studentId => courseCode[]
    mapping(string => Institution) public institutions;
    mapping(address => bool) public authorizedInstitutions;
    mapping(string => bool) public institutionExists;
    
    // Events
    event StudentRegistered(
        uint256 indexed studentId, 
        string firstName, 
        string lastName, 
        string institution
    );
    event StudentUpdated(uint256 indexed studentId, StudentStatus status, uint256 gpa);
    event CourseAdded(
        uint256 indexed studentId, 
        string courseCode, 
        string courseName, 
        uint256 grade
    );
    event InstitutionRegistered(string institutionName, address authorizedAddress);
    event StudentStatusChanged(uint256 indexed studentId, StudentStatus oldStatus, StudentStatus newStatus);
    
    // Modifiers
    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this function");
        _;
    }
    
    modifier onlyAuthorizedInstitution() {
        require(authorizedInstitutions[msg.sender], "Not an authorized institution");
        _;
    }
    
    modifier studentExists(uint256 _studentId) {
        require(students[_studentId].exists, "Student does not exist");
        _;
    }
    
    modifier validStudentId(uint256 _studentId) {
        require(_studentId > 0 && _studentId <= totalStudents, "Invalid student ID");
        _;
    }
    
    // Constructor
    constructor() {
        owner = msg.sender;
        totalStudents = 0;
        totalInstitutions = 0;
    }
    
    /**
     * @dev Core Function 1: Register a new student
     * @param _firstName Student's first name
     * @param _lastName Student's last name
     * @param _email Student's email address
     * @param _dateOfBirth Student's date of birth (timestamp)
     * @param _institution Institution name
     * @param _gradeLevel Student's academic level
     */
    function registerStudent(
        string memory _firstName,
        string memory _lastName,
        string memory _email,
        uint256 _dateOfBirth,
        string memory _institution,
        GradeLevel _gradeLevel
    ) external onlyAuthorizedInstitution returns (uint256) {
        require(bytes(_firstName).length > 0, "First name cannot be empty");
        require(bytes(_lastName).length > 0, "Last name cannot be empty");
        require(bytes(_email).length > 0, "Email cannot be empty");
        require(_dateOfBirth > 0, "Invalid date of birth");
        require(institutionExists[_institution], "Institution not registered");
        
        totalStudents++;
        uint256 newStudentId = totalStudents;
        
        students[newStudentId] = Student({
            studentId: newStudentId,
            firstName: _firstName,
            lastName: _lastName,
            email: _email,
            dateOfBirth: _dateOfBirth,
            institution: _institution,
            gradeLevel: _gradeLevel,
            status: StudentStatus.Active,
            enrollmentDate: block.timestamp,
            gpa: 0,
            exists: true
        });
        
        // Update institution student count
        institutions[_institution].studentCount++;
        
        emit StudentRegistered(newStudentId, _firstName, _lastName, _institution);
        return newStudentId;
    }
    
    /**
     * @dev Core Function 2: Update student academic record
     * @param _studentId Student's unique identifier
     * @param _status New student status
     * @param _gpa New GPA (multiplied by 100, e.g., 350 = 3.50)
     * @param _gradeLevel New grade level if promoted
     */
    function updateStudentRecord(
        uint256 _studentId,
        StudentStatus _status,
        uint256 _gpa,
        GradeLevel _gradeLevel
    ) external onlyAuthorizedInstitution studentExists(_studentId) {
        require(_gpa <= 400, "GPA cannot exceed 4.00 (400)");
        
        Student storage student = students[_studentId];
        
        // Check if the calling institution is authorized for this student
        require(
            keccak256(bytes(institutions[student.institution].name)) == keccak256(bytes(student.institution)) &&
            institutions[student.institution].authorizedAddress == msg.sender,
            "Not authorized for this student's institution"
        );
        
        StudentStatus oldStatus = student.status;
        
        // Update student information
        student.status = _status;
        student.gpa = _gpa;
        student.gradeLevel = _gradeLevel;
        
        emit StudentUpdated(_studentId, _status, _gpa);
        
        if (oldStatus != _status) {
            emit StudentStatusChanged(_studentId, oldStatus, _status);
        }
    }
    
    /**
     * @dev Core Function 3: Add course record to student
     * @param _studentId Student's unique identifier
     * @param _courseCode Unique course code
     * @param _courseName Course name
     * @param _credits Course credit hours
     * @param _grade Course grade (0-100)
     * @param _semester Semester/term
     * @param _year Academic year
     */
    function addCourseRecord(
        uint256 _studentId,
        string memory _courseCode,
        string memory _courseName,
        uint256 _credits,
        uint256 _grade,
        string memory _semester,
        uint256 _year
    ) external onlyAuthorizedInstitution studentExists(_studentId) {
        require(bytes(_courseCode).length > 0, "Course code cannot be empty");
        require(bytes(_courseName).length > 0, "Course name cannot be empty");
        require(_credits > 0 && _credits <= 10, "Credits must be between 1-10");
        require(_grade <= 100, "Grade cannot exceed 100");
        require(_year >= 2000 && _year <= 2100, "Invalid year");
        
        Student storage student = students[_studentId];
        
        // Verify institution authorization
        require(
            institutions[student.institution].authorizedAddress == msg.sender,
            "Not authorized for this student's institution"
        );
        
        // Check if course already exists for this student
        require(
            !studentCourses[_studentId][_courseCode].completed,
            "Course record already exists"
        );
        
        // Add course record
        studentCourses[_studentId][_courseCode] = Course({
            courseCode: _courseCode,
            courseName: _courseName,
            credits: _credits,
            grade: _grade,
            semester: _semester,
            year: _year,
            completed: true
        });
        
        // Add to student's course list
        studentCoursesList[_studentId].push(_courseCode);
        
        // Recalculate GPA
        _updateStudentGPA(_studentId);
        
        emit CourseAdded(_studentId, _courseCode, _courseName, _grade);
    }
    
    // Internal function to calculate and update student GPA
    function _updateStudentGPA(uint256 _studentId) internal {
        string[] memory courseList = studentCoursesList[_studentId];
        if (courseList.length == 0) return;
        
        uint256 totalGradePoints = 0;
        uint256 totalCredits = 0;
        
        for (uint256 i = 0; i < courseList.length; i++) {
            Course memory course = studentCourses[_studentId][courseList[i]];
            if (course.completed) {
                // Convert percentage grade to 4.0 scale
                uint256 gradePoints = _convertToGradePoints(course.grade);
                totalGradePoints += gradePoints * course.credits;
                totalCredits += course.credits;
            }
        }
        
        if (totalCredits > 0) {
            students[_studentId].gpa = totalGradePoints / totalCredits;
        }
    }
    
    // Convert percentage grade to 4.0 scale (multiplied by 100)
    function _convertToGradePoints(uint256 _percentage) internal pure returns (uint256) {
        if (_percentage >= 97) return 400; // 4.0
        if (_percentage >= 93) return 370; // 3.7
        if (_percentage >= 90) return 330; // 3.3
        if (_percentage >= 87) return 300; // 3.0
        if (_percentage >= 83) return 270; // 2.7
        if (_percentage >= 80) return 230; // 2.3
        if (_percentage >= 77) return 200; // 2.0
        if (_percentage >= 73) return 170; // 1.7
        if (_percentage >= 70) return 130; // 1.3
        if (_percentage >= 67) return 100; // 1.0
        return 0; // 0.0
    }
    
    // Institution management functions
    function registerInstitution(
        string memory _name,
        string memory _location,
        address _authorizedAddress
    ) external onlyOwner {
        require(bytes(_name).length > 0, "Institution name cannot be empty");
        require(_authorizedAddress != address(0), "Invalid authorized address");
        require(!institutionExists[_name], "Institution already registered");
        
        institutions[_name] = Institution({
            name: _name,
            location: _location,
            authorizedAddress: _authorizedAddress,
            isActive: true,
            studentCount: 0
        });
        
        authorizedInstitutions[_authorizedAddress] = true;
        institutionExists[_name] = true;
        totalInstitutions++;
        
        emit InstitutionRegistered(_name, _authorizedAddress);
    }
    
    // View functions
    function getStudentInfo(uint256 _studentId) 
        external 
        view 
        studentExists(_studentId)
        returns (
            string memory firstName,
            string memory lastName,
            string memory email,
            string memory institution,
            GradeLevel gradeLevel,
            StudentStatus status,
            uint256 gpa,
            uint256 enrollmentDate
        ) 
    {
        Student memory student = students[_studentId];
        return (
            student.firstName,
            student.lastName,
            student.email,
            student.institution,
            student.gradeLevel,
            student.status,
            student.gpa,
            student.enrollmentDate
        );
    }
    
    function getStudentCourses(uint256 _studentId) 
        external 
        view 
        studentExists(_studentId)
        returns (string[] memory) 
    {
        return studentCoursesList[_studentId];
    }
    
    function getCourseDetails(uint256 _studentId, string memory _courseCode) 
        external 
        view 
        studentExists(_studentId)
        returns (
            string memory courseName,
            uint256 credits,
            uint256 grade,
            string memory semester,
            uint256 year,
            bool completed
        ) 
    {
        Course memory course = studentCourses[_studentId][_courseCode];
        require(course.completed, "Course not found");
        
        return (
            course.courseName,
            course.credits,
            course.grade,
            course.semester,
            course.year,
            course.completed
        );
    }
    
    function getInstitutionInfo(string memory _institutionName) 
        external 
        view 
        returns (
            string memory name,
            string memory location,
            address authorizedAddress,
            bool isActive,
            uint256 studentCount
        ) 
    {
        require(institutionExists[_institutionName], "Institution does not exist");
        Institution memory institution = institutions[_institutionName];
        
        return (
            institution.name,
            institution.location,
            institution.authorizedAddress,
            institution.isActive,
            institution.studentCount
        );
    }
    
    // Admin functions
    function deactivateInstitution(string memory _institutionName) external onlyOwner {
        require(institutionExists[_institutionName], "Institution does not exist");
        institutions[_institutionName].isActive = false;
        authorizedInstitutions[institutions[_institutionName].authorizedAddress] = false;
    }
    
    function transferOwnership(address _newOwner) external onlyOwner {
        require(_newOwner != address(0), "Invalid new owner address");
        owner = _newOwner;
    }
    
    // Emergency functions
    function updateStudentStatus(uint256 _studentId, StudentStatus _status) 
        external 
        onlyOwner 
        studentExists(_studentId) 
    {
        StudentStatus oldStatus = students[_studentId].status;
        students[_studentId].status = _status;
        emit StudentStatusChanged(_studentId, oldStatus, _status);
    }
}
